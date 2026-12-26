mod client;
mod lecture;
mod model;
mod news;
mod seed;
mod server;
mod store;

use std::collections::HashSet;
use std::fs;
use std::net::SocketAddr;
use std::path::PathBuf;

use clap::{Args, Parser, Subcommand};
use serde::Serialize;

use crate::client::BackendClient;
use crate::lecture::{ImportOptions, LectureCmd, import_all_lectures, import_lecture_dir, scan_lectures};
use crate::model::{
    AttachVideoReq, CardTreeNodeDto, CreateCardReq, CreateCollectionReq, LinkCardReq,
    SetUiFocusReq, SlideDeckFileSpec, UiFocusDto,
};
use crate::news::{
    NewsChannelCmd, NewsCmd, NewsDigestCmd, NewsItemCmd, date_digest_card_id, date_sort_order,
    ensure_date_digest, import_news_batch_file, list_news_channels, list_news_digests,
    list_news_items, normalize_date_key, register_news_channel, resolve_optional_markdown,
    search_news_and_graph,
};
use crate::store::{DataLayout, Store, generate_id, sanitize_slug};

#[derive(Debug, Parser)]
#[command(
    name = "crawler-shell",
    version,
    about = "Local AI-curated hierarchical knowledge tree & Canvas artifact hub (UnionID + Calcit/Respo)"
)]
struct Cli {
    /// Override local runtime data directory (defaults to `<repo>/.local-data`, gitignored)
    #[arg(long, global = true, env = "CRAWLER_SHELL_DATA_DIR")]
    data_dir: Option<PathBuf>,

    /// Local server URL used by CLI commands when server is running
    #[arg(
        long,
        global = true,
        env = "CRAWLER_SHELL_SERVER_URL",
        default_value = "http://127.0.0.1:4310"
    )]
    server_url: String,

    /// Emit machine-readable JSON output (recommended for AI Agents)
    #[arg(long, global = true)]
    json: bool,

    #[command(subcommand)]
    command: Commands,
}

#[derive(Debug, Subcommand)]
enum Commands {
    /// Start the local HTTP API, SSE live-sync, media/iframe static host, and web server
    Serve {
        /// Listen address
        #[arg(long, default_value = "127.0.0.1:4310")]
        addr: SocketAddr,

        /// Seed starter collection if database is empty
        #[arg(long)]
        seed_if_empty: bool,
    },

    /// Inspect health, connection mode, storage path, and workspace counts
    Status,

    /// Populate starter collection into `.local-data/`
    SeedDemo,

    /// Manage thematic collections
    Collection {
        #[command(subcommand)]
        action: CollectionCmd,
    },

    /// Manage hierarchical concept cards (tree drill-down, cross-links, Canvas frames, notes, media)
    Card {
        #[command(subcommand)]
        action: CardCmd,
    },

    /// Import rendered video lecture folders into illustrated, video-synced readable pages
    Lecture {
        #[command(subcommand)]
        action: LectureCmd,
    },

    /// Manage daily news channels, date digests, short news items, focal deep-dives, and associative search
    News {
        #[command(subcommand)]
        action: NewsCmd,
    },

    /// Read or clear the UI selection / node currently targeted by the user in the browser
    Focus {
        #[command(subcommand)]
        action: Option<FocusCmd>,
    },
}

#[derive(Debug, Subcommand)]
enum FocusCmd {
    /// Display the user's current UI selection / targeted card & section (default)
    Show,
    /// Print a ready-to-paste Markdown prompt block for the current UI focus
    Prompt,
    /// Set or update UI focus target from CLI
    Set {
        card_id: String,
        #[arg(long, default_value = "card")]
        zone: String,
        #[arg(long, default_value_t = -1)]
        slide: i64,
        #[arg(long, default_value = "")]
        text: String,
        #[arg(long, default_value = "")]
        note: String,
    },
    /// Clear the stored UI focus target
    Clear,
}

#[derive(Debug, Subcommand)]
enum CollectionCmd {
    /// List all collections
    List,

    /// Create or upsert a collection
    Create {
        #[arg(long)]
        id: Option<String>,
        #[arg(long)]
        title: String,
        #[arg(long, default_value = "")]
        summary: String,
        #[arg(long, default_value = "general")]
        topic: String,
        /// Collection kind: `topic` (long-term knowledge topic) or `news` (daily news briefing channel)
        #[arg(long)]
        kind: Option<String>,
        #[arg(long, value_delimiter = ',')]
        tags: Vec<String>,
        #[arg(long, default_value = "active")]
        status: String,
    },

    /// Update collection status (`pinned`, `active`, or `archived`)
    Status { id: String, status: String },

    /// Delete a collection and all cards inside it
    Delete { id: String },
}

/// Shared hierarchy & pedagogical metadata accepted by every `card add-*` subcommand
#[derive(Debug, Clone, Args)]
struct CardMetaArgs {
    /// Optional explicit card slug ID (passing existing ID upserts in place)
    #[arg(long)]
    id: Option<String>,
    /// Target collection ID
    #[arg(long)]
    collection: String,
    /// Card title
    #[arg(long)]
    title: String,
    /// Optional parent concept card ID (forms layer-by-layer drill-down tree; omit for root entry concept)
    #[arg(long)]
    parent: Option<String>,
    /// Comma-separated related concept card IDs (cross-branch or cross-collection links)
    #[arg(long, value_delimiter = ',')]
    related: Vec<String>,
    /// Curiosity hook / guiding question answered by this card
    #[arg(long)]
    question: Option<String>,
    /// Accompanying structured notes / formulas / explanation (can be attached to Canvas frames, images, videos too!)
    #[arg(long)]
    notes: Option<String>,
    /// Read accompanying notes from a Markdown/text file
    #[arg(long)]
    notes_file: Option<PathBuf>,
    /// Sibling display order (smaller numbers appear first, e.g. 10, 20, 30)
    #[arg(long, default_value_t = 0)]
    order: i64,
    /// Optional `YYYY-MM-DD` date anchor (used for daily news digests & items)
    #[arg(long)]
    date: Option<String>,
    /// Optional external reference / source URL attached to the card
    #[arg(long)]
    source_url: Option<String>,
    /// Producer agent identifier
    #[arg(long, default_value = "agent")]
    agent: String,
    /// Comma-separated tags
    #[arg(long, value_delimiter = ',')]
    tags: Vec<String>,
    /// Pin card at top of siblings
    #[arg(long)]
    pinned: bool,
}

impl CardMetaArgs {
    fn resolve_notes(&self) -> Result<Option<String>, String> {
        if let Some(path) = &self.notes_file {
            let text = fs::read_to_string(path)
                .map_err(|e| format!("failed reading notes file {}: {e}", path.display()))?;
            Ok(Some(text))
        } else {
            Ok(self.notes.clone())
        }
    }
}

#[derive(Debug, Subcommand)]
enum CardCmd {
    /// List cards with optional collection, modality, and parent filters
    List {
        #[arg(long)]
        collection: Option<String>,
        #[arg(long)]
        kind: Option<String>,
        /// Filter by parent card ID (pass `root` for top-level entry concepts only)
        #[arg(long)]
        parent: Option<String>,
    },

    /// Display the hierarchical concept tree (recommended before adding deeper child nodes)
    Tree {
        /// Optional collection ID filter
        #[arg(long)]
        collection: Option<String>,
    },

    /// Get full details of a single card
    Get { id: String },

    /// Query associative neighborhood of a card (explicit bidirectional links, focal children, and shared-tag resonances)
    Related {
        id: String,
        #[arg(long, default_value_t = 12)]
        limit: usize,
    },

    /// Update parent, cross-links, guiding question, notes, or sort order on an existing card
    Link {
        /// Card ID to update
        id: String,
        /// Set new parent card ID (pass `root` to promote to top-level entry concept)
        #[arg(long)]
        parent: Option<String>,
        /// Replace related card IDs (comma-separated)
        #[arg(long, value_delimiter = ',')]
        related: Option<Vec<String>>,
        /// Append related card IDs idempotently without clearing existing links (comma-separated)
        #[arg(long, value_delimiter = ',')]
        add_related: Option<Vec<String>>,
        /// Update guiding question
        #[arg(long)]
        question: Option<String>,
        /// Update accompanying notes
        #[arg(long)]
        notes: Option<String>,
        /// Read accompanying notes from file
        #[arg(long)]
        notes_file: Option<PathBuf>,
        /// Update sibling sort order
        #[arg(long)]
        order: Option<i64>,
        /// Update `YYYY-MM-DD` date key
        #[arg(long)]
        date: Option<String>,
        /// Update primary external source URL
        #[arg(long)]
        source_url: Option<String>,
    },

    /// Add or upsert a text / Markdown concept note card
    AddNote {
        #[command(flatten)]
        meta: CardMetaArgs,
        #[arg(long)]
        markdown: Option<String>,
        #[arg(long)]
        markdown_file: Option<PathBuf>,
    },

    /// Ingest a local image file into `.local-data/media/` and add/upsert an Image card
    AddImage {
        #[command(flatten)]
        meta: CardMetaArgs,
        #[arg(long)]
        file: PathBuf,
        #[arg(long, default_value = "")]
        caption: String,
        #[arg(long)]
        alt: Option<String>,
    },

    /// Ingest a local video file (auto-normalizing to browser-playable MP4/WebM + auto-extracting poster frame) and add/upsert a Video card
    AddVideo {
        #[command(flatten)]
        meta: CardMetaArgs,
        #[arg(long)]
        file: PathBuf,
        #[arg(long)]
        poster: Option<PathBuf>,
        #[arg(long, default_value = "")]
        caption: String,
        /// Zero-copy symlink an already browser-ready H.264 `.mp4` instead of copying into `.local-data/media/`
        #[arg(long)]
        link: bool,
    },

    /// Add or upsert a structured Slide Deck card (no HTML needed! Accepts JSON slides + optional synthesized video)
    AddDeck {
        #[command(flatten)]
        meta: CardMetaArgs,
        /// Path to JSON file containing `[{"title": "...", "bullets": [...], ...}]` or `{"slides": [...]}`
        #[arg(long)]
        slides_file: Option<PathBuf>,
        /// Inline JSON string of slides array/object
        #[arg(long)]
        slides_json: Option<String>,
        /// Optional accompanying synthesized video file (auto-normalized to browser-safe MP4/WebM)
        #[arg(long)]
        video: Option<PathBuf>,
        /// Optional poster image (auto-extracted from video if omitted)
        #[arg(long)]
        poster: Option<PathBuf>,
    },

    /// Attach or replace a synthesized video on an existing `deck` (Slide Deck) or `video` card
    AttachVideo {
        /// Existing card ID (`deck` or `video`)
        id: String,
        /// Local video file to ingest & normalize
        #[arg(long)]
        file: PathBuf,
        /// Optional poster image (auto-extracted from video via ffmpeg if omitted)
        #[arg(long)]
        poster: Option<PathBuf>,
        /// Optional updated caption (for `video` cards)
        #[arg(long)]
        caption: Option<String>,
    },

    /// Ingest an interactive HTML/Canvas mini-page into `.local-data/frames/` and add/upsert an Iframe card
    AddFrame {
        #[command(flatten)]
        meta: CardMetaArgs,
        #[arg(long)]
        html_file: Option<PathBuf>,
        #[arg(long)]
        dir: Option<PathBuf>,
        #[arg(long, default_value = "index.html")]
        entry: String,
        #[arg(long)]
        inline_html: Option<String>,
        #[arg(long, default_value_t = 440)]
        height: i64,
        #[arg(long, default_value = "")]
        summary: String,
    },

    /// Add or upsert an external reference / source link card
    AddLink {
        #[command(flatten)]
        meta: CardMetaArgs,
        #[arg(long)]
        url: String,
        #[arg(long)]
        domain: Option<String>,
        #[arg(long, default_value = "")]
        excerpt: String,
    },

    /// Pin or unpin a card
    Pin {
        id: String,
        #[arg(long)]
        unpin: bool,
    },

    /// Delete a card by ID
    Delete { id: String },
}

fn print_out<T: Serialize>(as_json: bool, value: &T, human: impl FnOnce(&T)) {
    if as_json {
        match serde_json::to_string_pretty(value) {
            Ok(s) => println!("{s}"),
            Err(e) => eprintln!("JSON serialization error: {e}"),
        }
    } else {
        human(value);
    }
}

fn format_focus_prompt(f: &UiFocusDto) -> String {
    if !f.active || f.card_id.is_empty() {
        return "当前尚未在 crawler-shell 网页中锁定或选中任何卡片/段落。".into();
    }
    let mut lines = Vec::new();
    lines.push("[crawler-shell 界面定位]".to_owned());
    if !f.collection_id.is_empty() {
        if f.collection_title.is_empty() {
            lines.push(format!("- 集合: `{}`", f.collection_id));
        } else {
            lines.push(format!("- 集合: `{}` ({})", f.collection_id, f.collection_title));
        }
    }
    lines.push(format!(
        "- 卡片: `{}` [{}] 《{}》",
        f.card_id, f.card_kind, f.card_title
    ));
    let loc = if f.slide_index >= 0 {
        let ts = if f.start_sec >= 0.0 {
            let s = f.start_sec.floor() as u64;
            format!(" ({:02}:{:02})", s / 60, s % 60)
        } else {
            String::new()
        };
        format!(
            "第 {} 节 · {}{}",
            f.slide_index + 1,
            if f.slide_title.is_empty() { "分镜段落" } else { &f.slide_title },
            ts
        )
    } else {
        match f.zone.as_str() {
            "question" => "核心追问 / 导读区 (question)".into(),
            "notes" => "配套讲义与推导区 (notes / markdown)".into(),
            "frame" => "Canvas 交互实验舞台 (frame)".into(),
            _ => "整张卡片 (card)".into(),
        }
    };
    lines.push(format!("- 区域: {loc}"));
    if !f.selected_text.is_empty() {
        let quoted = f
            .selected_text
            .lines()
            .map(|l| format!("  > {l}"))
            .collect::<Vec<_>>()
            .join("\n");
        lines.push(format!("- 选中内容:\n{quoted}"));
    }
    if !f.user_note.is_empty() {
        lines.push(format!("- 处理要求: {}", f.user_note));
    }
    if f.mode == "news-expand" {
        lines.push(format!(
            "- 建议执行: 围绕上述选中焦点联网搜索补充背景，并用 `./bin/crawler-shell --json news expand --item \"{}\" --point \"...\" --takeaway \"...\" --markdown-file /tmp/expand.md` 挂载焦点深挖卡片（同时可通过 `./bin/crawler-shell --json news search \"...\"` 查找并传入 `--related` 关联已有卡片）",
            f.card_id
        ));
    }
    lines.push(format!(
        "- 查看详情: `./bin/crawler-shell --json card get \"{}\"`",
        f.card_id
    ));
    lines.join("\n")
}

fn print_tree_human(nodes: &[CardTreeNodeDto], prefix: &str) {
    for (idx, node) in nodes.iter().enumerate() {
        let is_last = idx + 1 == nodes.len();
        let branch = if prefix.is_empty() {
            "● "
        } else if is_last {
            "└─ "
        } else {
            "├─ "
        };
        let rel_suffix = if node.related_ids.is_empty() {
            String::new()
        } else {
            format!("  <-> [{}]", node.related_ids.join(", "))
        };
        println!(
            "{prefix}{branch}[{}] {} — {}{rel_suffix}",
            node.kind, node.id, node.title
        );
        let child_prefix = if prefix.is_empty() {
            "   ".to_owned()
        } else if is_last {
            format!("{prefix}   ")
        } else {
            format!("{prefix}│  ")
        };
        if !node.question.is_empty() {
            println!("{child_prefix}? {}", node.question);
        }
        if !node.children.is_empty() {
            print_tree_human(&node.children, &child_prefix);
        }
    }
}

#[tokio::main]
async fn main() {
    let cli = Cli::parse();
    if let Err(err) = run(cli).await {
        eprintln!("Error: {err}");
        std::process::exit(1);
    }
}

async fn run(cli: Cli) -> Result<(), String> {
    match cli.command {
        Commands::Serve {
            addr,
            seed_if_empty,
        } => {
            let layout = DataLayout::resolve(cli.data_dir.as_deref())?;
            let store = Store::open(layout)?;
            if seed_if_empty {
                let snap = store.workspace_snapshot()?;
                if snap.collections.is_empty() && snap.cards.is_empty() {
                    seed::seed_demo_workspace(&store)?;
                    println!(
                        "Seeded initial starter collection into {}",
                        store.layout.root.display()
                    );
                }
            }
            println!(
                "Local data directory (gitignored): {}",
                store.layout.root.display()
            );
            server::run_server(store, addr).await
        }

        other => {
            let server_url = cli.server_url.clone();
            let data_dir = cli.data_dir.clone();
            let as_json = cli.json;
            tokio::task::spawn_blocking(move || {
                run_cli_blocking(other, &server_url, data_dir.as_deref(), as_json)
            })
            .await
            .map_err(|e| format!("CLI worker panicked: {e}"))?
        }
    }
}

fn run_cli_blocking(
    cmd: Commands,
    server_url: &str,
    data_dir: Option<&std::path::Path>,
    as_json: bool,
) -> Result<(), String> {
    let client = BackendClient::connect(server_url, data_dir)?;

    match cmd {
        Commands::Serve { .. } => unreachable!(),

        Commands::Status => {
            let health = client.health()?;
            let snap = client.workspace()?;
            let report = serde_json::json!({
                "mode": client.mode_label(),
                "health": health,
                "stats": snap.stats,
            });
            print_out(as_json, &report, |_| {
                println!("crawler-shell status: OK");
                println!("  mode:        {}", client.mode_label());
                println!("  data_dir:    {}", health.data_dir);
                println!(
                    "  schema:      rev {} ({})",
                    health.schema_revision, health.schema_hash
                );
                println!(
                    "  collections: {} (news_channels={}) | cards: {} (news_items={}, roots={}, deck={}, video={}, frame={}, note={}, image={}, link={})",
                    snap.stats.total_collections,
                    snap.stats.news_channels,
                    snap.stats.total_cards,
                    snap.stats.news_items,
                    snap.stats.root_cards,
                    snap.stats.deck_cards,
                    snap.stats.video_cards,
                    snap.stats.frame_cards,
                    snap.stats.note_cards,
                    snap.stats.image_cards,
                    snap.stats.link_cards
                );
            });
        }

        Commands::SeedDemo => {
            let snap = client.seed_demo()?;
            print_out(as_json, &snap.stats, |s| {
                println!(
                    "Starter workspace ready in {} ({} collections, {} cards).",
                    snap.data_dir, s.total_collections, s.total_cards
                );
            });
        }

        Commands::Collection { action } => match action {
            CollectionCmd::List => {
                let cols = client.list_collections()?;
                print_out(as_json, &cols, |items| {
                    if items.is_empty() {
                        println!("No collections yet.");
                    } else {
                        for c in items {
                            println!(
                                "[{}:{}] {} ({}) — {} roots / {} total cards | topic={} | tags={}",
                                c.kind,
                                c.status,
                                c.id,
                                c.title,
                                c.root_count,
                                c.card_count,
                                c.topic,
                                c.tags.join(",")
                            );
                        }
                    }
                });
            }
            CollectionCmd::Create {
                id,
                title,
                summary,
                topic,
                kind,
                tags,
                status,
            } => {
                let created = client.create_collection(CreateCollectionReq {
                    id,
                    title,
                    summary,
                    topic,
                    kind,
                    tags,
                    status: Some(status),
                })?;
                print_out(as_json, &created, |c| {
                    println!("Created collection '{}' ({}) [{}]", c.id, c.title, c.status);
                });
            }
            CollectionCmd::Status { id, status } => {
                let updated = client.update_collection_status(&id, &status)?;
                print_out(as_json, &updated, |c| {
                    println!("Updated collection '{}' -> status={}", c.id, c.status);
                });
            }
            CollectionCmd::Delete { id } => {
                client.delete_collection(&id)?;
                let res = serde_json::json!({ "ok": true, "deleted_collection": id });
                print_out(as_json, &res, |_| {
                    println!("Deleted collection '{id}' and its cards.");
                });
            }
        },

        Commands::Card { action } => match action {
            CardCmd::List {
                collection,
                kind,
                parent,
            } => {
                let cards = client.list_cards(
                    collection.as_deref(),
                    kind.as_deref(),
                    parent.as_deref(),
                )?;
                print_out(as_json, &cards, |items| {
                    if items.is_empty() {
                        println!("No matching cards.");
                    } else {
                        for c in items {
                            let pin_mark = if c.pinned { "*" } else { " " };
                            let parent_info = if c.parent_id.is_empty() {
                                "root".to_owned()
                            } else {
                                format!("parent={}", c.parent_id)
                            };
                            println!(
                                "{pin_mark}[{:<5}] {} ({}, children={}) — {} [collection={}]",
                                c.kind, c.id, parent_info, c.child_count, c.title, c.collection_id
                            );
                        }
                    }
                });
            }
            CardCmd::Tree { collection } => {
                let tree = client.card_tree(collection.as_deref())?;
                print_out(as_json, &tree, |nodes| {
                    if nodes.is_empty() {
                        println!("No concept cards in tree.");
                    } else {
                        print_tree_human(nodes, "");
                    }
                });
            }
            CardCmd::Get { id } => {
                let card = client.get_card(&id)?;
                print_out(as_json, &card, |c| {
                    println!("Card: {} ({})", c.title, c.id);
                    println!("  collection: {}", c.collection_id);
                    if !c.date_key.is_empty() {
                        println!("  date:       {}", c.date_key);
                    }
                    if !c.source_url.is_empty() {
                        println!("  source_url: {}", c.source_url);
                    }
                    println!(
                        "  parent:     {}",
                        if c.parent_id.is_empty() {
                            "(root entry)"
                        } else {
                            &c.parent_id
                        }
                    );
                    println!("  children:   {}", c.child_count);
                    println!("  related:    {}", c.related_ids.join(", "));
                    println!("  question:   {}", c.question);
                    println!("  kind:       {}", c.kind);
                    println!("  agent:      {}", c.source_agent);
                    println!("  tags:       {}", c.tags.join(", "));
                    if !c.notes.is_empty() {
                        println!("  notes:\n{}", c.notes);
                    }
                });
            }
            CardCmd::Related { id, limit } => {
                let assoc = client.card_associations(&id, limit)?;
                print_out(as_json, &assoc, |a| {
                    println!(
                        "Associations for '{}' ({}) [collection={}]:",
                        a.target_id, a.target_title, a.collection_id
                    );
                    println!("  Explicit links ({}):", a.explicit_links.len());
                    for m in &a.explicit_links {
                        println!(
                            "    - [{}] {} — {} ({})",
                            m.relation, m.card.id, m.card.title, m.collection_title
                        );
                    }
                    println!("  Direct focal sub-cards ({}):", a.children.len());
                    for ch in &a.children {
                        println!("    - {} — {}", ch.id, ch.title);
                    }
                    println!("  Tag & concept resonances ({}):", a.tag_resonances.len());
                    for m in &a.tag_resonances {
                        println!(
                            "    - [score={}] {} — {} ({}) [tags: {}]",
                            m.score,
                            m.card.id,
                            m.card.title,
                            m.collection_title,
                            m.shared_tags.join(",")
                        );
                    }
                });
            }
            CardCmd::Link {
                id,
                parent,
                related,
                add_related,
                question,
                notes,
                notes_file,
                order,
                date,
                source_url,
            } => {
                let resolved_notes = if let Some(path) = notes_file {
                    Some(
                        fs::read_to_string(&path)
                            .map_err(|e| format!("failed reading {}: {e}", path.display()))?,
                    )
                } else {
                    notes
                };
                let clear_parent = matches!(parent.as_deref(), Some("root"));
                let updated = client.link_card(
                    &id,
                    LinkCardReq {
                        parent_id: parent,
                        clear_parent,
                        related_ids: related,
                        add_related_ids: add_related,
                        question,
                        notes: resolved_notes,
                        sort_order: order,
                        date_key: date,
                        source_url,
                    },
                )?;
                print_out(as_json, &updated, |c| {
                    println!(
                        "Linked card '{}' (parent='{}', related=[{}])",
                        c.id,
                        c.parent_id,
                        c.related_ids.join(",")
                    );
                });
            }
            CardCmd::AddNote {
                meta,
                markdown,
                markdown_file,
            } => {
                let content = if let Some(path) = markdown_file {
                    fs::read_to_string(&path)
                        .map_err(|e| format!("failed reading {}: {e}", path.display()))?
                } else if let Some(inline) = markdown {
                    inline
                } else {
                    return Err("provide either --markdown or --markdown-file".into());
                };
                let notes = meta.resolve_notes()?;
                let created = client.create_card(CreateCardReq {
                    id: meta.id,
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "note".into(),
                    markdown: Some(content),
                    media_rel_path: None,
                    poster_rel_path: None,
                    caption: None,
                    alt_text: None,
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted note card '{}' (parent='{}') in '{}'",
                        c.id, c.parent_id, c.collection_id
                    );
                });
            }
            CardCmd::AddImage {
                meta,
                file,
                caption,
                alt,
            } => {
                let notes = meta.resolve_notes()?;
                let prefix = meta.id.clone().unwrap_or_else(|| generate_id("img"));
                let rel_media = client.layout().ingest_media_file(&file, &prefix)?;
                let title_clone = meta.title.clone();
                let created = client.create_card(CreateCardReq {
                    id: Some(prefix),
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "image".into(),
                    markdown: None,
                    media_rel_path: Some(rel_media),
                    poster_rel_path: None,
                    caption: Some(caption),
                    alt_text: Some(alt.unwrap_or(title_clone)),
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted image card '{}' -> {} (parent='{}')",
                        c.id, c.media_url, c.parent_id
                    );
                });
            }
            CardCmd::AddVideo {
                meta,
                file,
                poster,
                caption,
                link,
            } => {
                let notes = meta.resolve_notes()?;
                let prefix = meta.id.clone().unwrap_or_else(|| generate_id("vid"));
                let ingested = if link {
                    client
                        .layout()
                        .link_or_ingest_lecture_video(&file, poster.as_deref(), &prefix, false)?
                } else {
                    client
                        .layout()
                        .ingest_video_file(&file, poster.as_deref(), &prefix)?
                };
                let created = client.create_card(CreateCardReq {
                    id: Some(prefix),
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "video".into(),
                    markdown: None,
                    media_rel_path: Some(ingested.video_rel_path),
                    poster_rel_path: ingested.poster_rel_path,
                    caption: Some(caption),
                    alt_text: None,
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted video card '{}' -> {} [{}] (poster='{}')",
                        c.id, c.media_url, ingested.normalized_note, c.poster_url
                    );
                });
            }
            CardCmd::AddDeck {
                meta,
                slides_file,
                slides_json,
                video,
                poster,
            } => {
                let raw_json = if let Some(path) = slides_file {
                    fs::read_to_string(&path)
                        .map_err(|e| format!("failed reading slides file {}: {e}", path.display()))?
                } else if let Some(inline) = slides_json {
                    inline
                } else {
                    return Err(
                        "provide either --slides-file <deck.json> or --slides-json '[...]'"
                            .into(),
                    );
                };
                let parsed: SlideDeckFileSpec = serde_json::from_str(&raw_json)
                    .map_err(|e| format!("invalid slides JSON format: {e}"))?;
                let deck_id = meta.id.clone().unwrap_or_else(|| generate_id("deck"));
                let slide_rows = client
                    .layout()
                    .materialize_slide_inputs(&deck_id, parsed.into_slides())?;

                let (video_rel, poster_rel) = if let Some(vpath) = video {
                    let ing = client
                        .layout()
                        .ingest_video_file(&vpath, poster.as_deref(), &deck_id)?;
                    (Some(ing.video_rel_path), ing.poster_rel_path)
                } else if let Some(ppath) = poster {
                    let p_rel = client
                        .layout()
                        .ingest_media_file(&ppath, &format!("{deck_id}-poster"))?;
                    (None, Some(p_rel))
                } else {
                    (None, None)
                };

                let notes = meta.resolve_notes()?;
                let created = client.create_card(CreateCardReq {
                    id: Some(deck_id),
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "deck".into(),
                    markdown: None,
                    media_rel_path: video_rel,
                    poster_rel_path: poster_rel,
                    caption: None,
                    alt_text: None,
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: Some(slide_rows),
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted slide deck card '{}' ({} slides, video='{}', parent='{}')",
                        c.id,
                        c.slides.len(),
                        c.media_url,
                        c.parent_id
                    );
                });
            }
            CardCmd::AttachVideo {
                id,
                file,
                poster,
                caption,
            } => {
                let ing = client
                    .layout()
                    .ingest_video_file(&file, poster.as_deref(), &id)?;
                let updated = client.attach_video(
                    &id,
                    AttachVideoReq {
                        media_rel_path: ing.video_rel_path,
                        poster_rel_path: ing.poster_rel_path,
                        caption,
                    },
                )?;
                print_out(as_json, &updated, |c| {
                    println!(
                        "Attached video to '{}' -> {} [{}] (poster='{}')",
                        c.id, c.media_url, ing.normalized_note, c.poster_url
                    );
                });
            }
            CardCmd::AddFrame {
                meta,
                html_file,
                dir,
                entry,
                inline_html,
                height,
                summary,
            } => {
                let notes = meta.resolve_notes()?;
                let slug = meta.id.clone().unwrap_or_else(|| generate_id("frame"));
                let frame_rel = if let Some(d) = dir {
                    client.layout().ingest_frame_dir(&slug, &d, &entry)?
                } else if let Some(f) = html_file {
                    client.layout().ingest_html_file(&slug, &f)?
                } else if let Some(html) = inline_html {
                    client.layout().ingest_inline_html(&slug, &html)?
                } else {
                    return Err(
                        "provide one of --html-file <file.html>, --dir <folder>, or --inline-html '<html...>'"
                            .into(),
                    );
                };

                let created = client.create_card(CreateCardReq {
                    id: Some(slug),
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "frame".into(),
                    markdown: None,
                    media_rel_path: None,
                    poster_rel_path: None,
                    caption: None,
                    alt_text: None,
                    frame_rel_path: Some(frame_rel),
                    inline_html: None,
                    height_px: Some(height),
                    summary: Some(summary),
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted frame card '{}' -> {} (parent='{}')",
                        c.id, c.frame_url, c.parent_id
                    );
                });
            }
            CardCmd::AddLink {
                meta,
                url,
                domain,
                excerpt,
            } => {
                let notes = meta.resolve_notes()?;
                let created = client.create_card(CreateCardReq {
                    id: meta.id,
                    collection_id: meta.collection,
                    parent_id: meta.parent,
                    related_ids: meta.related,
                    question: meta.question,
                    notes,
                    sort_order: Some(meta.order),
                    date_key: meta.date,
                    source_url: meta.source_url,
                    title: meta.title,
                    source_agent: Some(meta.agent),
                    tags: meta.tags,
                    pinned: meta.pinned,
                    kind: "link".into(),
                    markdown: None,
                    media_rel_path: None,
                    poster_rel_path: None,
                    caption: None,
                    alt_text: None,
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: Some(url),
                    domain,
                    excerpt: Some(excerpt),
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Upserted link card '{}' -> {} (parent='{}')",
                        c.id, c.link_url, c.parent_id
                    );
                });
            }
            CardCmd::Pin { id, unpin } => {
                let updated = client.set_card_pinned(&id, !unpin)?;
                print_out(as_json, &updated, |c| {
                    println!("Card '{}' pinned={}", c.id, c.pinned);
                });
            }
            CardCmd::Delete { id } => {
                client.delete_card(&id)?;
                let res = serde_json::json!({ "ok": true, "deleted_card": id });
                print_out(as_json, &res, |_| {
                    println!("Deleted card '{id}'.");
                });
            }
        },

        Commands::Lecture { action } => match action {
            LectureCmd::Scan { root } => {
                let items = scan_lectures(&root)?;
                print_out(as_json, &items, |list| {
                    println!(
                        "Discovered {} rendered lecture projects in {}:",
                        list.len(),
                        root.display()
                    );
                    for item in list {
                        println!(
                            "  - {:<28} | eps={} | {:<26} | col={} | docs={}",
                            item.slug,
                            item.episode_count,
                            item.timeline_source,
                            item.suggested_collection,
                            if item.companion_docs.is_empty() {
                                "-".to_owned()
                            } else {
                                item.companion_docs.join(", ")
                            }
                        );
                    }
                });
            }

            LectureCmd::Import {
                dir,
                collection,
                parent,
                id,
                order,
                related,
                granularity,
                copy_video,
                skip_frames,
                refresh_frames,
                omit_companion_notes,
            } => {
                let mut known_cols: HashSet<String> = client
                    .list_collections()
                    .unwrap_or_default()
                    .into_iter()
                    .map(|c| c.id)
                    .collect();
                let opts = ImportOptions {
                    collection,
                    parent,
                    explicit_id: id,
                    order,
                    related,
                    scene_granularity: granularity.trim().eq_ignore_ascii_case("scene"),
                    copy_video,
                    skip_frames,
                    refresh_frames,
                    omit_companion_notes,
                };
                let summary = import_lecture_dir(&client, &dir, &opts, &mut known_cols)?;
                print_out(as_json, &summary, |s| {
                    println!(
                        "Imported lecture '{}' -> collection='{}', root_card='{}' ({} eps, {} sections, {} new frames)",
                        s.slug,
                        s.collection_id,
                        s.root_card_id,
                        s.episode_count,
                        s.total_sections,
                        s.extracted_frames
                    );
                });
            }

            LectureCmd::ImportAll {
                root,
                collection,
                granularity,
                copy_video,
                skip_frames,
                refresh_frames,
            } => {
                let report = import_all_lectures(
                    &client,
                    &root,
                    collection,
                    granularity.trim().eq_ignore_ascii_case("scene"),
                    copy_video,
                    skip_frames,
                    refresh_frames,
                )?;
                print_out(as_json, &report, |r| {
                    println!(
                        "Imported {} lecture projects ({} episodes, {} sections, {} extracted frames) across {} collections:",
                        r.imported_projects,
                        r.total_episodes,
                        r.total_sections,
                        r.extracted_frames,
                        r.collections_touched.len()
                    );
                    for c in &r.collections_touched {
                        println!("  * collection: {c}");
                    }
                });
            }
        },

        Commands::News { action } => match action {
            NewsCmd::Channel { action: ch_act } => match ch_act {
                NewsChannelCmd::List => {
                    let channels = list_news_channels(&client)?;
                    print_out(as_json, &channels, |items| {
                        if items.is_empty() {
                            println!("No news channels registered yet (use `crawler-shell news channel register`).");
                        } else {
                            for c in items {
                                println!(
                                    "[{}] {} ({}) — {} date issues / {} total cards | topic={} | tags={}",
                                    c.status,
                                    c.id,
                                    c.title,
                                    c.root_count,
                                    c.card_count,
                                    c.topic,
                                    c.tags.join(",")
                                );
                            }
                        }
                    });
                }
                NewsChannelCmd::Register {
                    id,
                    title,
                    topic,
                    summary,
                    tags,
                    pinned,
                } => {
                    let ch = register_news_channel(&client, id, title, topic, summary, tags, pinned)?;
                    print_out(as_json, &ch, |c| {
                        println!(
                            "Registered news channel '{}' ({}) [topic={}, status={}]",
                            c.id, c.title, c.topic, c.status
                        );
                    });
                }
            },

            NewsCmd::Digest { action: dig_act } => match dig_act {
                NewsDigestCmd::List { channel, date } => {
                    let digests = list_news_digests(&client, channel.as_deref(), date.as_deref())?;
                    print_out(as_json, &digests, |items| {
                        if items.is_empty() {
                            println!("No news digests found.");
                        } else {
                            for d in items {
                                println!(
                                    "[{}] {} ({}) — {} items | {}",
                                    d.date_key, d.id, d.channel_title, d.item_count, d.summary
                                );
                            }
                        }
                    });
                }
                NewsDigestCmd::Upsert {
                    channel,
                    date,
                    title,
                    summary,
                    markdown,
                    tags,
                    agent,
                } => {
                    let dk = normalize_date_key(date.as_deref())?;
                    let ch_clean = sanitize_slug(&channel);
                    let cols = client.list_collections()?;
                    let ch_meta = cols
                        .into_iter()
                        .find(|c| c.id == ch_clean)
                        .ok_or_else(|| {
                            format!(
                                "news channel '{ch_clean}' does not exist; register it first with `news channel register`"
                            )
                        })?;
                    let digest_id = date_digest_card_id(&ch_clean, &dk);
                    let eff_title = title
                        .map(|t| t.trim().to_owned())
                        .filter(|t| !t.is_empty())
                        .unwrap_or_else(|| format!("{dk} · {}", ch_meta.title));
                    let eff_summary = if summary.trim().is_empty() {
                        format!("{dk} · {} 每日精选简报", ch_meta.title)
                    } else {
                        summary.trim().to_owned()
                    };
                    let eff_md = if markdown.trim().is_empty() {
                        eff_summary.clone()
                    } else {
                        markdown
                    };
                    let mut tag_vec = tags;
                    if !tag_vec.iter().any(|t| t == "daily-digest") {
                        tag_vec.push("daily-digest".into());
                    }
                    let card = client.create_card(CreateCardReq {
                        id: Some(digest_id),
                        collection_id: ch_clean,
                        parent_id: None,
                        related_ids: Vec::new(),
                        question: Some(eff_summary),
                        notes: None,
                        sort_order: Some(date_sort_order(&dk)),
                        date_key: Some(dk.clone()),
                        source_url: None,
                        title: eff_title,
                        source_agent: Some(agent),
                        tags: tag_vec,
                        pinned: false,
                        kind: "note".into(),
                        markdown: Some(eff_md),
                        media_rel_path: None,
                        poster_rel_path: None,
                        caption: None,
                        alt_text: None,
                        frame_rel_path: None,
                        inline_html: None,
                        height_px: None,
                        summary: None,
                        link_url: None,
                        domain: None,
                        excerpt: None,
                        slides: None,
                    })?;
                    print_out(as_json, &card, |c| {
                        println!(
                            "Upserted daily digest '{}' [date={}, channel={}]",
                            c.id, c.date_key, c.collection_id
                        );
                    });
                }
            },

            NewsCmd::Item { action: item_act } => match item_act {
                NewsItemCmd::List { channel, date } => {
                    let items = list_news_items(&client, channel.as_deref(), date.as_deref())?;
                    print_out(as_json, &items, |list| {
                        if list.is_empty() {
                            println!("No news items found.");
                        } else {
                            for c in list {
                                println!(
                                    "[{} | {}] {} — {} (deep_points={}, related={})",
                                    c.date_key,
                                    c.collection_id,
                                    c.id,
                                    c.title,
                                    c.child_count,
                                    c.related_ids.len()
                                );
                                if !c.question.is_empty() {
                                    println!("    {}", c.question);
                                }
                            }
                        }
                    });
                }
                NewsItemCmd::Add {
                    channel,
                    date,
                    id,
                    title,
                    takeaway,
                    url,
                    markdown,
                    markdown_file,
                    related,
                    tags,
                    order,
                    pinned,
                    agent,
                } => {
                    let dk = normalize_date_key(date.as_deref())?;
                    let ch_clean = sanitize_slug(&channel);
                    let digest = ensure_date_digest(&client, &ch_clean, &dk, &agent)?;
                    let body = resolve_optional_markdown(markdown, markdown_file, &takeaway)?;
                    let item_id = id
                        .map(|s| sanitize_slug(&s))
                        .unwrap_or_else(|| generate_id(&format!("{ch_clean}-{}", dk.replace('-', ""))));
                    let created = client.create_card(CreateCardReq {
                        id: Some(item_id),
                        collection_id: ch_clean,
                        parent_id: Some(digest.id),
                        related_ids: related,
                        question: Some(takeaway),
                        notes: None,
                        sort_order: Some(order),
                        date_key: Some(dk),
                        source_url: url,
                        title,
                        source_agent: Some(agent),
                        tags,
                        pinned,
                        kind: "note".into(),
                        markdown: Some(body),
                        media_rel_path: None,
                        poster_rel_path: None,
                        caption: None,
                        alt_text: None,
                        frame_rel_path: None,
                        inline_html: None,
                        height_px: None,
                        summary: None,
                        link_url: None,
                        domain: None,
                        excerpt: None,
                        slides: None,
                    })?;
                    print_out(as_json, &created, |c| {
                        println!(
                            "Added news item '{}' under digest '{}' [date={}, channel={}]",
                            c.id, c.parent_id, c.date_key, c.collection_id
                        );
                    });
                }
            },

            NewsCmd::Expand {
                item,
                id,
                point,
                takeaway,
                url,
                markdown,
                markdown_file,
                related,
                tags,
                order,
                agent,
            } => {
                let parent_card = client.get_card(&item)?;
                let body = resolve_optional_markdown(markdown, markdown_file, &takeaway)?;
                let exp_id = id
                    .map(|s| sanitize_slug(&s))
                    .unwrap_or_else(|| generate_id(&format!("{}-pt", sanitize_slug(&item))));
                let created = client.create_card(CreateCardReq {
                    id: Some(exp_id),
                    collection_id: parent_card.collection_id.clone(),
                    parent_id: Some(parent_card.id),
                    related_ids: related,
                    question: Some(takeaway),
                    notes: None,
                    sort_order: Some(order),
                    date_key: if parent_card.date_key.is_empty() {
                        None
                    } else {
                        Some(parent_card.date_key)
                    },
                    source_url: url,
                    title: point,
                    source_agent: Some(agent),
                    tags,
                    pinned: false,
                    kind: "note".into(),
                    markdown: Some(body),
                    media_rel_path: None,
                    poster_rel_path: None,
                    caption: None,
                    alt_text: None,
                    frame_rel_path: None,
                    inline_html: None,
                    height_px: None,
                    summary: None,
                    link_url: None,
                    domain: None,
                    excerpt: None,
                    slides: None,
                })?;
                print_out(as_json, &created, |c| {
                    println!(
                        "Attached focal deep-dive '{}' under '{}' [related={}]",
                        c.id,
                        c.parent_id,
                        c.related_ids.join(",")
                    );
                });
            }

            NewsCmd::Search {
                query,
                channel,
                date,
                news_only,
                limit,
            } => {
                let hits = search_news_and_graph(
                    &client,
                    &query,
                    channel.as_deref(),
                    date.as_deref(),
                    news_only,
                    limit,
                )?;
                print_out(as_json, &hits, |list| {
                    if list.is_empty() {
                        println!("No matches for '{query}'.");
                    } else {
                        for m in list {
                            let date_tag = if m.card.date_key.is_empty() {
                                String::new()
                            } else {
                                format!(" · {}", m.card.date_key)
                            };
                            println!(
                                "[score={:<2} | {}:{}{}] {} — {}",
                                m.score,
                                m.collection_kind,
                                m.card.collection_id,
                                date_tag,
                                m.card.id,
                                m.card.title
                            );
                        }
                    }
                });
            }

            NewsCmd::Import { file } => {
                let report = import_news_batch_file(&client, &file)?;
                print_out(as_json, &report, |r| {
                    println!(
                        "Imported {} briefing(s): {} channels, {} digests, {} news items, {} focal deep-dives [channels: {}]",
                        r.briefings_processed,
                        r.channels_upserted,
                        r.digests_upserted,
                        r.items_upserted,
                        r.expansions_upserted,
                        r.touched_channels.join(", ")
                    );
                });
            }
        },

        Commands::Focus { action } => match action.unwrap_or(FocusCmd::Show) {
            FocusCmd::Show => {
                let focus = client.get_focus()?;
                print_out(as_json, &focus, |f| {
                    println!("{}", format_focus_prompt(f));
                });
            }
            FocusCmd::Prompt => {
                let focus = client.get_focus()?;
                if as_json {
                    let out = serde_json::json!({
                        "active": focus.active,
                        "prompt": format_focus_prompt(&focus),
                        "focus": focus,
                    });
                    print_out(true, &out, |_| {});
                } else {
                    println!("{}", format_focus_prompt(&focus));
                }
            }
            FocusCmd::Set {
                card_id,
                zone,
                slide,
                text,
                note,
            } => {
                let updated = client.set_focus(SetUiFocusReq {
                    mode: "cli".into(),
                    card_id,
                    zone,
                    slide_index: slide,
                    selected_text: text,
                    user_note: note,
                    ..Default::default()
                })?;
                print_out(as_json, &updated, |f| {
                    println!("{}", format_focus_prompt(f));
                });
            }
            FocusCmd::Clear => {
                let cleared = client.clear_focus()?;
                print_out(as_json, &cleared, |_| {
                    println!("Cleared UI focus target.");
                });
            }
        },
    }

    Ok(())
}
