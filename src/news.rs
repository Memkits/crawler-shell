use std::fs;
use std::path::PathBuf;
use std::process::Command;

use clap::Subcommand;
use serde::{Deserialize, Serialize};

use crate::client::BackendClient;
use crate::model::{
    CardDto, CollectionDto, CreateCardReq, CreateCollectionReq, RelatedMatchDto,
};
use crate::store::{generate_id, sanitize_slug};

#[derive(Debug, Subcommand)]
pub enum NewsCmd {
    /// Register or list pre-configured daily news briefing channels (`Collection.kind = "news"`)
    Channel {
        #[command(subcommand)]
        action: NewsChannelCmd,
    },

    /// Create, update, or list date-anchored daily digest issues (`YYYY-MM-DD`) inside a news channel
    Digest {
        #[command(subcommand)]
        action: NewsDigestCmd,
    },

    /// Add or list concise daily news item cards under a channel's date digest
    Item {
        #[command(subcommand)]
        action: NewsItemCmd,
    },

    /// Attach a focused follow-up investigation / background search card onto a specific point of a news item
    Expand {
        /// Parent news item card ID (or parent focal card ID) to attach under
        #[arg(long)]
        item: String,

        /// Optional deterministic card slug ID (upserts in place on re-run)
        #[arg(long)]
        id: Option<String>,

        /// Concise title of the focal point / background concept investigated
        #[arg(long)]
        point: String,

        /// 1-2 sentence distilled finding shown upfront on the card
        #[arg(long)]
        takeaway: String,

        /// Optional primary reference / source URL discovered during follow-up search
        #[arg(long)]
        url: Option<String>,

        /// Detailed Markdown synthesis (inline)
        #[arg(long)]
        markdown: Option<String>,

        /// Detailed Markdown synthesis (from file)
        #[arg(long)]
        markdown_file: Option<PathBuf>,

        /// Cross-link related news item IDs or permanent knowledge card IDs (comma-separated)
        #[arg(long, value_delimiter = ',')]
        related: Vec<String>,

        /// Comma-separated tags for associative discovery
        #[arg(long, value_delimiter = ',')]
        tags: Vec<String>,

        /// Display order among sibling focal points
        #[arg(long, default_value_t = 10)]
        order: i64,

        /// Producer agent identifier
        #[arg(long, default_value = "news-researcher")]
        agent: String,
    },

    /// Associative search across daily news items, expanded focal points, and existing knowledge cards
    Search {
        /// Keyword(s) or tag(s) to query
        query: String,

        /// Filter to a specific channel or collection ID
        #[arg(long)]
        channel: Option<String>,

        /// Filter to a specific `YYYY-MM-DD` date
        #[arg(long)]
        date: Option<String>,

        /// Search only within `kind = "news"` channels (by default searches both news and knowledge topics for cross-linking)
        #[arg(long)]
        news_only: bool,

        /// Maximum number of matches to return
        #[arg(long, default_value_t = 20)]
        limit: usize,
    },

    /// Batch-import one or more daily news briefings (channels, date digests, items, and nested focal deep-dives) from a single JSON file
    Import {
        /// Path to JSON file containing a briefing object, array of briefings, or `{"briefings": [...]}`
        #[arg(long)]
        file: PathBuf,
    },
}

#[derive(Debug, Subcommand)]
pub enum NewsChannelCmd {
    /// List all registered news channels (`kind = "news"`)
    List,

    /// Pre-register or update a news category channel
    Register {
        /// Stable channel slug ID (e.g. `news-pl`, `news-math`)
        #[arg(long)]
        id: String,

        /// Human-readable channel name
        #[arg(long)]
        title: String,

        /// Domain category (`programming-languages`, `mathematics`, `systems-and-ai`, etc.)
        #[arg(long, default_value = "general")]
        topic: String,

        /// Brief description of what daily news this channel tracks
        #[arg(long, default_value = "")]
        summary: String,

        /// Default focus tags / tracked keywords (comma-separated)
        #[arg(long, value_delimiter = ',')]
        tags: Vec<String>,

        /// Pin this channel at the top
        #[arg(long)]
        pinned: bool,
    },
}

#[derive(Debug, Subcommand)]
pub enum NewsDigestCmd {
    /// List daily digest issues across one or all news channels
    List {
        #[arg(long)]
        channel: Option<String>,
        #[arg(long)]
        date: Option<String>,
    },

    /// Create or update a `YYYY-MM-DD` date digest root card on a news channel
    Upsert {
        /// Registered news channel ID
        #[arg(long)]
        channel: String,

        /// Date in `YYYY-MM-DD` format (defaults to today's local date)
        #[arg(long)]
        date: Option<String>,

        /// Optional custom digest headline (defaults to `<YYYY-MM-DD> 每日简报`)
        #[arg(long)]
        title: Option<String>,

        /// 1-2 sentence executive summary of the day's key theme
        #[arg(long, default_value = "")]
        summary: String,

        /// Optional overview Markdown body
        #[arg(long, default_value = "")]
        markdown: String,

        /// Comma-separated tags
        #[arg(long, value_delimiter = ',')]
        tags: Vec<String>,

        /// Producer agent identifier
        #[arg(long, default_value = "news-agent")]
        agent: String,
    },
}

#[derive(Debug, Subcommand)]
pub enum NewsItemCmd {
    /// List news item cards (optionally filtered by channel and/or `YYYY-MM-DD` date)
    List {
        #[arg(long)]
        channel: Option<String>,
        #[arg(long)]
        date: Option<String>,
    },

    /// Add or upsert a concise daily news item card under `<channel>` on `<date>`
    Add {
        /// Target news channel ID
        #[arg(long)]
        channel: String,

        /// Date in `YYYY-MM-DD` format (defaults to today's local date)
        #[arg(long)]
        date: Option<String>,

        /// Optional explicit card slug ID (upserts in place on re-run)
        #[arg(long)]
        id: Option<String>,

        /// Crisp news item headline
        #[arg(long)]
        title: String,

        /// Short 1-2 sentence core takeaway displayed directly in the daily briefing stream
        #[arg(long)]
        takeaway: String,

        /// Primary external news source URL
        #[arg(long)]
        url: Option<String>,

        /// Enriched background & structured context Markdown (inline)
        #[arg(long)]
        markdown: Option<String>,

        /// Enriched background & structured context Markdown (from file)
        #[arg(long)]
        markdown_file: Option<PathBuf>,

        /// Cross-linked card IDs (other news items or existing knowledge topic cards, comma-separated)
        #[arg(long, value_delimiter = ',')]
        related: Vec<String>,

        /// Comma-separated tags
        #[arg(long, value_delimiter = ',')]
        tags: Vec<String>,

        /// Display order within the day's digest (e.g. 10, 20, 30)
        #[arg(long, default_value_t = 10)]
        order: i64,

        /// Pin as top story of the day
        #[arg(long)]
        pinned: bool,

        /// Producer agent identifier
        #[arg(long, default_value = "news-agent")]
        agent: String,
    },
}

#[derive(Debug, Serialize)]
pub struct NewsDigestSummaryDto {
    pub id: String,
    pub channel_id: String,
    pub channel_title: String,
    pub date_key: String,
    pub title: String,
    pub summary: String,
    pub item_count: i64,
}

pub fn today_local_ymd() -> String {
    if let Ok(out) = Command::new("date").arg("+%Y-%m-%d").output()
        && out.status.success()
    {
        let s = String::from_utf8_lossy(&out.stdout).trim().to_owned();
        if s.len() == 10 && s.as_bytes()[4] == b'-' && s.as_bytes()[7] == b'-' {
            return s;
        }
    }
    "2026-01-01".to_owned()
}

pub fn normalize_date_key(raw: Option<&str>) -> Result<String, String> {
    let s = match raw.map(str::trim).filter(|x| !x.is_empty()) {
        Some(v) => v.to_owned(),
        None => today_local_ymd(),
    };
    let parts: Vec<&str> = s.split('-').collect();
    if parts.len() != 3
        || parts[0].len() != 4
        || parts[1].len() != 2
        || parts[2].len() != 2
        || !parts.iter().all(|p| p.chars().all(|c| c.is_ascii_digit()))
    {
        return Err(format!(
            "invalid date '{s}' (expected YYYY-MM-DD, e.g. 2026-12-27)"
        ));
    }
    Ok(s)
}

pub fn date_digest_card_id(channel_id: &str, date_key: &str) -> String {
    format!("{}-{}", sanitize_slug(channel_id), date_key)
}

/// Negative `YYYYMMDD` integer so newer dates sort naturally before older dates.
pub fn date_sort_order(date_key: &str) -> i64 {
    let digits: String = date_key.chars().filter(|c| c.is_ascii_digit()).collect();
    digits.parse::<i64>().map(|n| -n).unwrap_or(0)
}

pub fn ensure_date_digest(
    client: &BackendClient,
    channel_id: &str,
    date_key: &str,
    agent: &str,
) -> Result<CardDto, String> {
    let digest_id = date_digest_card_id(channel_id, date_key);
    if let Ok(existing) = client.get_card(&digest_id) {
        return Ok(existing);
    }
    let cols = client.list_collections()?;
    let ch = cols
        .into_iter()
        .find(|c| c.id == channel_id)
        .ok_or_else(|| {
            format!(
                "news channel '{channel_id}' is not registered yet; register it first with `crawler-shell news channel register --id {channel_id} --title ...`"
            )
        })?;
    client.create_card(CreateCardReq {
        id: Some(digest_id),
        collection_id: channel_id.to_owned(),
        parent_id: None,
        related_ids: Vec::new(),
        question: Some(format!("{} · {} 精选简报", date_key, ch.title)),
        notes: None,
        sort_order: Some(date_sort_order(date_key)),
        date_key: Some(date_key.to_owned()),
        source_url: None,
        title: format!("{date_key} · {}", ch.title),
        source_agent: Some(agent.to_owned()),
        tags: vec!["daily-digest".into()],
        pinned: false,
        kind: "note".into(),
        markdown: Some(format!(
            "**{}**（`{}`）按日归档简报。点击下方各条简讯可查看背景细化、原文出处及焦点关联深挖卡片。",
            ch.title, date_key
        )),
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
    })
}

pub fn list_news_channels(client: &BackendClient) -> Result<Vec<CollectionDto>, String> {
    let cols = client.list_collections()?;
    Ok(cols.into_iter().filter(|c| c.kind == "news").collect())
}

pub fn list_news_digests(
    client: &BackendClient,
    channel: Option<&str>,
    date: Option<&str>,
) -> Result<Vec<NewsDigestSummaryDto>, String> {
    let snap = client.workspace()?;
    let news_cols: std::collections::HashMap<&str, &str> = snap
        .collections
        .iter()
        .filter(|c| c.kind == "news")
        .map(|c| (c.id.as_str(), c.title.as_str()))
        .collect();
    let mut out = Vec::new();
    for card in &snap.cards {
        let Some(&ch_title) = news_cols.get(card.collection_id.as_str()) else {
            continue;
        };
        if !card.parent_id.is_empty() {
            continue;
        }
        if let Some(ch) = channel.map(str::trim).filter(|s| !s.is_empty())
            && card.collection_id != ch
        {
            continue;
        }
        if let Some(d) = date.map(str::trim).filter(|s| !s.is_empty())
            && card.date_key != d
        {
            continue;
        }
        out.push(NewsDigestSummaryDto {
            id: card.id.clone(),
            channel_id: card.collection_id.clone(),
            channel_title: ch_title.to_owned(),
            date_key: card.date_key.clone(),
            title: card.title.clone(),
            summary: card.question.clone(),
            item_count: card.child_count,
        });
    }
    out.sort_by(|a, b| {
        b.date_key
            .cmp(&a.date_key)
            .then_with(|| a.channel_id.cmp(&b.channel_id))
    });
    Ok(out)
}

pub fn list_news_items(
    client: &BackendClient,
    channel: Option<&str>,
    date: Option<&str>,
) -> Result<Vec<CardDto>, String> {
    let snap = client.workspace()?;
    let news_col_ids: std::collections::HashSet<String> = snap
        .collections
        .iter()
        .filter(|c| c.kind == "news")
        .map(|c| c.id.clone())
        .collect();
    let root_ids: std::collections::HashSet<String> = snap
        .cards
        .iter()
        .filter(|c| news_col_ids.contains(&c.collection_id) && c.parent_id.is_empty())
        .map(|c| c.id.clone())
        .collect();

    let mut items: Vec<CardDto> = snap
        .cards
        .into_iter()
        .filter(|c| {
            news_col_ids.contains(&c.collection_id) && root_ids.contains(&c.parent_id)
        })
        .filter(|c| {
            channel
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .is_none_or(|ch| c.collection_id == ch)
        })
        .filter(|c| {
            date.map(str::trim)
                .filter(|s| !s.is_empty())
                .is_none_or(|d| c.date_key == d)
        })
        .collect();

    items.sort_by(|a, b| {
        b.date_key
            .cmp(&a.date_key)
            .then_with(|| b.pinned.cmp(&a.pinned))
            .then_with(|| a.sort_order.cmp(&b.sort_order))
    });
    Ok(items)
}

pub fn resolve_optional_markdown(
    inline: Option<String>,
    file: Option<PathBuf>,
    fallback_takeaway: &str,
) -> Result<String, String> {
    if let Some(path) = file {
        fs::read_to_string(&path)
            .map_err(|e| format!("failed reading markdown file {}: {e}", path.display()))
    } else if let Some(md) = inline
        && !md.trim().is_empty()
    {
        Ok(md)
    } else {
        Ok(fallback_takeaway.to_owned())
    }
}

pub fn register_news_channel(
    client: &BackendClient,
    id: String,
    title: String,
    topic: String,
    summary: String,
    tags: Vec<String>,
    pinned: bool,
) -> Result<CollectionDto, String> {
    client.create_collection(CreateCollectionReq {
        id: Some(sanitize_slug(&id)),
        title,
        summary,
        topic,
        kind: Some("news".into()),
        tags,
        status: Some(if pinned { "pinned" } else { "active" }.into()),
    })
}

pub fn search_news_and_graph(
    client: &BackendClient,
    query: &str,
    channel: Option<&str>,
    date: Option<&str>,
    news_only: bool,
    limit: usize,
) -> Result<Vec<RelatedMatchDto>, String> {
    client.search_cards(query, channel, news_only, date, limit)
}

#[derive(Debug, Clone, Deserialize)]
pub struct NewsChannelSpec {
    pub id: String,
    pub title: String,
    #[serde(default = "default_general_topic")]
    pub topic: String,
    #[serde(default)]
    pub summary: String,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub pinned: bool,
}

fn default_general_topic() -> String {
    "general".to_owned()
}

fn default_news_agent() -> String {
    "news-agent".to_owned()
}

#[derive(Debug, Clone, Deserialize)]
pub struct NewsExpansionSpec {
    #[serde(default)]
    pub id: Option<String>,
    pub point: String,
    pub takeaway: String,
    #[serde(default)]
    pub url: Option<String>,
    #[serde(default)]
    pub markdown: Option<String>,
    #[serde(default)]
    pub related: Vec<String>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub order: Option<i64>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct NewsItemSpec {
    #[serde(default)]
    pub id: Option<String>,
    pub title: String,
    pub takeaway: String,
    #[serde(default)]
    pub url: Option<String>,
    #[serde(default)]
    pub markdown: Option<String>,
    #[serde(default)]
    pub related: Vec<String>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub order: Option<i64>,
    #[serde(default)]
    pub pinned: bool,
    #[serde(default)]
    pub expansions: Vec<NewsExpansionSpec>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct NewsBriefingSpec {
    #[serde(default)]
    pub channel: Option<NewsChannelSpec>,
    #[serde(default)]
    pub channel_id: Option<String>,
    #[serde(default)]
    pub date: Option<String>,
    #[serde(default)]
    pub digest_title: Option<String>,
    #[serde(default)]
    pub digest_summary: Option<String>,
    #[serde(default)]
    pub digest_markdown: Option<String>,
    #[serde(default = "default_news_agent")]
    pub agent: String,
    #[serde(default)]
    pub items: Vec<NewsItemSpec>,
}

#[derive(Debug, Clone, Deserialize)]
#[serde(untagged)]
pub enum NewsBatchFileSpec {
    Wrapped { briefings: Vec<NewsBriefingSpec> },
    Array(Vec<NewsBriefingSpec>),
    Single(NewsBriefingSpec),
}

impl NewsBatchFileSpec {
    pub fn into_vec(self) -> Vec<NewsBriefingSpec> {
        match self {
            Self::Single(b) => vec![b],
            Self::Array(v) => v,
            Self::Wrapped { briefings } => briefings,
        }
    }
}

#[derive(Debug, Serialize)]
pub struct NewsImportReportDto {
    pub briefings_processed: usize,
    pub channels_upserted: usize,
    pub digests_upserted: usize,
    pub items_upserted: usize,
    pub expansions_upserted: usize,
    pub touched_channels: Vec<String>,
}

pub fn import_news_batch_file(
    client: &BackendClient,
    file: &std::path::Path,
) -> Result<NewsImportReportDto, String> {
    let raw = fs::read_to_string(file)
        .map_err(|e| format!("failed reading briefing JSON {}: {e}", file.display()))?;
    let parsed: NewsBatchFileSpec = serde_json::from_str(&raw)
        .map_err(|e| format!("invalid news briefing JSON {}: {e}", file.display()))?;
    let briefings = parsed.into_vec();

    let mut channels_upserted = 0usize;
    let mut digests_upserted = 0usize;
    let mut items_upserted = 0usize;
    let mut expansions_upserted = 0usize;
    let mut touched_channels: Vec<String> = Vec::new();

    for b in &briefings {
        let ch_id = if let Some(ch_spec) = &b.channel {
            let created = register_news_channel(
                client,
                ch_spec.id.clone(),
                ch_spec.title.clone(),
                ch_spec.topic.clone(),
                ch_spec.summary.clone(),
                ch_spec.tags.clone(),
                ch_spec.pinned,
            )?;
            channels_upserted += 1;
            created.id
        } else if let Some(cid) = b.channel_id.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
            sanitize_slug(cid)
        } else {
            return Err("each briefing entry requires either `channel: {id, title, ...}` or `channel_id`".into());
        };

        if !touched_channels.contains(&ch_id) {
            touched_channels.push(ch_id.clone());
        }

        let dk = normalize_date_key(b.date.as_deref())?;
        let digest = if b.digest_title.is_some() || b.digest_summary.is_some() {
            let cols = client.list_collections()?;
            let ch_meta = cols
                .into_iter()
                .find(|c| c.id == ch_id)
                .ok_or_else(|| format!("news channel '{ch_id}' not found"))?;
            let digest_id = date_digest_card_id(&ch_id, &dk);
            let d_title = b
                .digest_title
                .as_deref()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_owned)
                .unwrap_or_else(|| format!("{dk} · {}", ch_meta.title));
            let d_sum = b
                .digest_summary
                .as_deref()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_owned)
                .unwrap_or_else(|| format!("{dk} · {} 每日简报", ch_meta.title));
            let d_md = b
                .digest_markdown
                .as_deref()
                .map(str::trim)
                .filter(|s| !s.is_empty())
                .map(str::to_owned)
                .unwrap_or_else(|| d_sum.clone());
            client.create_card(CreateCardReq {
                id: Some(digest_id),
                collection_id: ch_id.clone(),
                parent_id: None,
                related_ids: Vec::new(),
                question: Some(d_sum),
                notes: None,
                sort_order: Some(date_sort_order(&dk)),
                date_key: Some(dk.clone()),
                source_url: None,
                title: d_title,
                source_agent: Some(b.agent.clone()),
                tags: vec!["daily-digest".into()],
                pinned: false,
                kind: "note".into(),
                markdown: Some(d_md),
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
            })?
        } else {
            ensure_date_digest(client, &ch_id, &dk, &b.agent)?
        };
        digests_upserted += 1;

        for (idx, item) in b.items.iter().enumerate() {
            let item_id = item
                .id
                .as_deref()
                .map(sanitize_slug)
                .unwrap_or_else(|| generate_id(&format!("{ch_id}-{}", dk.replace('-', ""))));
            let body = item
                .markdown
                .clone()
                .filter(|m| !m.trim().is_empty())
                .unwrap_or_else(|| item.takeaway.clone());
            let created_item = client.create_card(CreateCardReq {
                id: Some(item_id),
                collection_id: ch_id.clone(),
                parent_id: Some(digest.id.clone()),
                related_ids: item.related.clone(),
                question: Some(item.takeaway.clone()),
                notes: None,
                sort_order: Some(item.order.unwrap_or(((idx + 1) as i64) * 10)),
                date_key: Some(dk.clone()),
                source_url: item.url.clone(),
                title: item.title.clone(),
                source_agent: Some(b.agent.clone()),
                tags: item.tags.clone(),
                pinned: item.pinned,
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
            items_upserted += 1;

            for (e_idx, exp) in item.expansions.iter().enumerate() {
                let exp_id = exp
                    .id
                    .as_deref()
                    .map(sanitize_slug)
                    .unwrap_or_else(|| generate_id(&format!("{}-pt", created_item.id)));
                let exp_body = exp
                    .markdown
                    .clone()
                    .filter(|m| !m.trim().is_empty())
                    .unwrap_or_else(|| exp.takeaway.clone());
                client.create_card(CreateCardReq {
                    id: Some(exp_id),
                    collection_id: ch_id.clone(),
                    parent_id: Some(created_item.id.clone()),
                    related_ids: exp.related.clone(),
                    question: Some(exp.takeaway.clone()),
                    notes: None,
                    sort_order: Some(exp.order.unwrap_or(((e_idx + 1) as i64) * 10)),
                    date_key: Some(dk.clone()),
                    source_url: exp.url.clone(),
                    title: exp.point.clone(),
                    source_agent: Some(b.agent.clone()),
                    tags: exp.tags.clone(),
                    pinned: false,
                    kind: "note".into(),
                    markdown: Some(exp_body),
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
                expansions_upserted += 1;
            }
        }
    }

    Ok(NewsImportReportDto {
        briefings_processed: briefings.len(),
        channels_upserted,
        digests_upserted,
        items_upserted,
        expansions_upserted,
        touched_channels,
    })
}
