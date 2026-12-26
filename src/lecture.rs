use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::Mutex;

use clap::Subcommand;
use serde::{Deserialize, Serialize};

use crate::client::BackendClient;
use crate::model::{CreateCardReq, CreateCollectionReq, LinkCardReq, SlideItemRow};
use crate::store::{ffmpeg_bin, probe_video_duration_sec, sanitize_slug};

pub const LECTURES_DIR_ENV: &str = "CRAWLER_SHELL_LECTURES_DIR";

#[derive(Debug, Subcommand)]
pub enum LectureCmd {
    /// Scan a lecture workspace directory and preview discoverable rendered video lectures
    Scan {
        /// Root directory containing `<slug>/` lecture folders
        #[arg(env = LECTURES_DIR_ENV)]
        root: PathBuf,
    },

    /// Import a single rendered lecture folder (`<root>/<slug>`) as an illustrated, video-synced readable page
    Import {
        /// Path to the lecture project directory (e.g. `/path/to/lectures/my-topic`)
        dir: PathBuf,

        /// Target collection ID (auto-classified & auto-created if omitted)
        #[arg(long)]
        collection: Option<String>,

        /// Optional parent card ID in the knowledge tree
        #[arg(long)]
        parent: Option<String>,

        /// Optional explicit card slug ID (defaults to folder slug)
        #[arg(long)]
        id: Option<String>,

        /// Sibling sort order
        #[arg(long, default_value_t = 0)]
        order: i64,

        /// Comma-separated related card IDs
        #[arg(long, value_delimiter = ',')]
        related: Vec<String>,

        /// Section granularity: `beat` (18-24 illustrated sections/video) or `scene` (6-8 acts/video)
        #[arg(long, default_value = "beat")]
        granularity: String,

        /// Physically copy/remux video into `.local-data/media/` instead of zero-copy Unix symlink
        #[arg(long)]
        copy_video: bool,

        /// Skip ffmpeg slide keyframe extraction
        #[arg(long)]
        skip_frames: bool,

        /// Force re-extracting slide keyframe JPEGs even if already cached in `.local-data/media/`
        #[arg(long)]
        refresh_frames: bool,

        /// Omit inlining companion Markdown handbooks into the deck's notes (useful when splitting handbook chapters into child cards)
        #[arg(long)]
        omit_companion_notes: bool,
    },

    /// Batch-import all rendered video lectures under a workspace directory into thematic collections
    ImportAll {
        /// Root directory containing `<slug>/` lecture folders
        #[arg(env = LECTURES_DIR_ENV)]
        root: PathBuf,

        /// Optional single target collection ID override (auto-groups into thematic collections when omitted)
        #[arg(long)]
        collection: Option<String>,

        /// Section granularity: `beat` or `scene`
        #[arg(long, default_value = "beat")]
        granularity: String,

        /// Physically copy/remux video instead of zero-copy symlink
        #[arg(long)]
        copy_video: bool,

        /// Skip ffmpeg slide keyframe extraction
        #[arg(long)]
        skip_frames: bool,

        /// Force re-extracting slide keyframe JPEGs even if cached
        #[arg(long)]
        refresh_frames: bool,
    },
}

#[derive(Debug, Clone, Serialize)]
pub struct ScannedLectureInfo {
    pub slug: String,
    pub dir: String,
    pub episode_count: usize,
    pub videos: Vec<String>,
    pub timeline_source: String,
    pub companion_docs: Vec<String>,
    pub suggested_collection: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct ImportedLectureSummary {
    pub slug: String,
    pub collection_id: String,
    pub root_card_id: String,
    pub card_ids: Vec<String>,
    pub episode_count: usize,
    pub total_sections: usize,
    pub extracted_frames: usize,
}

#[derive(Debug, Clone, Serialize)]
pub struct BatchImportReport {
    pub root: String,
    pub imported_projects: usize,
    pub total_episodes: usize,
    pub total_sections: usize,
    pub extracted_frames: usize,
    pub collections_touched: Vec<String>,
    pub items: Vec<ImportedLectureSummary>,
}

pub struct ImportOptions {
    pub collection: Option<String>,
    pub parent: Option<String>,
    pub explicit_id: Option<String>,
    pub order: i64,
    pub related: Vec<String>,
    pub scene_granularity: bool,
    pub copy_video: bool,
    pub skip_frames: bool,
    pub refresh_frames: bool,
    pub omit_companion_notes: bool,
}

// ============================================================================
// Raw JSON / SRT / Markdown Input Structures
// ============================================================================

#[derive(Debug, Clone, Deserialize)]
struct TlDoc {
    #[serde(default)]
    ep: Option<usize>,
    #[serde(default)]
    name: String,
    #[serde(default)]
    total: f64,
    #[serde(default)]
    scenes: Vec<TlScene>,
}

#[derive(Debug, Clone, Deserialize)]
struct TlScene {
    #[serde(default)]
    index: usize,
    #[serde(default)]
    title: String,
    #[serde(default)]
    start: f64,
    #[serde(rename = "T", default)]
    duration: f64,
    #[serde(default)]
    beats: Vec<TlBeat>,
}

#[derive(Debug, Clone, Deserialize)]
struct TlBeat {
    #[serde(default)]
    s: f64,
    #[serde(default)]
    d: f64,
    #[serde(default)]
    text: String,
}

#[derive(Debug, Clone, Deserialize)]
struct ScriptAct {
    #[serde(default)]
    ep: Option<usize>,
    #[serde(default)]
    chapter: String,
    #[serde(default)]
    title: String,
    #[serde(default)]
    beats: Vec<String>,
}

#[derive(Debug, Clone)]
struct SrtCue {
    start_sec: f64,
    end_sec: f64,
    norm_text: String,
}

#[derive(Debug, Clone)]
struct ParsedSection {
    act_num: usize,
    act_title: String,
    part_idx: usize,
    part_total: usize,
    start_sec: f64,
    end_sec: f64,
    sample_sec: f64,
    bullets: Vec<String>,
    narration: String,
}

#[derive(Debug, Clone, Default)]
struct ParsedDescMeta {
    recommended_title: Option<String>,
    summary_hook: Option<String>,
    tags: Vec<String>,
    raw_markdown: String,
}

struct FrameJob {
    video_path: PathBuf,
    sample_sec: f64,
    dest_path: PathBuf,
}

// ============================================================================
// Thematic Collection Taxonomy
// ============================================================================

struct CollectionPreset {
    id: &'static str,
    title: &'static str,
    topic: &'static str,
    summary: &'static str,
    tags: &'static [&'static str],
}

const PRESET_MATH_PHYSICS: CollectionPreset = CollectionPreset {
    id: "lectures-math-physics",
    title: "数学、物理与形式化推理讲堂",
    topic: "mathematics",
    summary: "涵盖数学结构、几何直觉、物理原理与形式化定理证明的图文视频精读合集",
    tags: &["mathematics", "physics", "proof", "video-lecture"],
};

const PRESET_PL_COMPILERS: CollectionPreset = CollectionPreset {
    id: "lectures-pl-compilers",
    title: "编程语言、类型系统与运行时",
    topic: "programming-languages",
    summary: "涵盖编译器架构、静态类型系统、函数式抽象、内存管理与并发运行时的图文视频讲义",
    tags: &["compiler", "type-system", "fp", "runtime", "video-lecture"],
};

const PRESET_WEB_GRAPHICS: CollectionPreset = CollectionPreset {
    id: "lectures-web-graphics",
    title: "现代前端、实时图形与 Web 标准",
    topic: "web-and-graphics",
    summary: "涵盖现代前端框架、浏览器与 Web 标准演进、设计系统及实时渲染图形学的图文视频讲义",
    tags: &["frontend", "graphics", "browser", "web", "video-lecture"],
};

const PRESET_SYSTEMS_AI: CollectionPreset = CollectionPreset {
    id: "lectures-systems-ai",
    title: "云原生架构、数据库与 AI 系统",
    topic: "systems-and-ai",
    summary: "涵盖分布式系统、容器与 WebAssembly 运维、数据库内核及神经网络架构的图文视频讲义",
    tags: &["systems", "cloud-native", "wasm", "ai-models", "video-lecture"],
};

const PRESET_SCIENCE_CULTURE: CollectionPreset = CollectionPreset {
    id: "lectures-science-culture",
    title: "跨学科科学、博弈推演与人文专题",
    topic: "interdisciplinary",
    summary: "涵盖演化科学、博弈策略推演与跨学科综合专题的图文视频讲义",
    tags: &["interdisciplinary", "science", "strategy", "video-lecture"],
};

const PRESET_GENERAL: CollectionPreset = CollectionPreset {
    id: "lectures-general",
    title: "技术视频图文讲义集",
    topic: "tech-lectures",
    summary: "由讲解视频工程自动抽取分镜插图、时间轴讲稿与配套手册生成的图文阅读合集",
    tags: &["video-lecture", "illustrated-guide"],
};

fn classify_preset(slug: &str, title_hint: &str, tags: &[String]) -> &'static CollectionPreset {
    let hay = format!(
        "{} {} {}",
        slug.to_ascii_lowercase(),
        title_hint.to_ascii_lowercase(),
        tags.join(" ").to_ascii_lowercase()
    );
    if [
        "math", "geometry", "algebra", "calculus", "topology", "proof", "theorem",
        "physics", "quantum", "mechanics", "数学", "几何", "代数", "物理", "定理", "证明",
    ]
    .iter()
    .any(|k| hay.contains(k))
    {
        &PRESET_MATH_PHYSICS
    } else if [
        "compiler", "type", "functional", "monad", "effect", "gc", "memory", "runtime",
        "async", "parser", "syntax", "language", "编译器", "类型", "函数式", "运行时",
    ]
    .iter()
    .any(|k| hay.contains(k))
    {
        &PRESET_PL_COMPILERS
    } else if [
        "css", "html", "browser", "web", "frontend", "ui", "design-system", "graphics",
        "shader", "render", "ray-tracing", "前端", "浏览器", "渲染", "图形", "组件",
    ]
    .iter()
    .any(|k| hay.contains(k))
    {
        &PRESET_WEB_GRAPHICS
    } else if [
        "cloud", "container", "kubernetes", "wasm", "wasi", "database", "storage",
        "distributed", "deploy", "ai", "neural", "model", "架构", "部署", "容器", "数据库",
    ]
    .iter()
    .any(|k| hay.contains(k))
    {
        &PRESET_SYSTEMS_AI
    } else if [
        "science", "biology", "evolution", "game", "strategy", "history", "culture",
        "科学", "演化", "博弈", "推演", "历史", "人文",
    ]
    .iter()
    .any(|k| hay.contains(k))
    {
        &PRESET_SCIENCE_CULTURE
    } else {
        &PRESET_GENERAL
    }
}

fn ensure_collection_exists(
    client: &BackendClient,
    explicit_col: Option<&str>,
    slug: &str,
    title_hint: &str,
    tags: &[String],
    known_cols: &mut HashSet<String>,
) -> Result<String, String> {
    if let Some(cid) = explicit_col.map(str::trim).filter(|s| !s.is_empty()) {
        let clean = sanitize_slug(cid);
        if !known_cols.contains(&clean) {
            client.create_collection(CreateCollectionReq {
                id: Some(clean.clone()),
                title: cid.to_owned(),
                summary: "由 crawler-shell lecture import 自动接入的视频图文讲义专题".into(),
                topic: "tech-lectures".into(),
                kind: Some("topic".into()),
                tags: vec!["video-lecture".into(), "video-deck".into()],
                status: Some("active".into()),
            })?;
            known_cols.insert(clean.clone());
        }
        return Ok(clean);
    }

    let preset = classify_preset(slug, title_hint, tags);
    if !known_cols.contains(preset.id) {
        client.create_collection(CreateCollectionReq {
            id: Some(preset.id.to_owned()),
            title: preset.title.to_owned(),
            summary: preset.summary.to_owned(),
            topic: preset.topic.to_owned(),
            kind: Some("topic".into()),
            tags: preset.tags.iter().map(|s| (*s).to_owned()).collect(),
            status: Some("active".into()),
        })?;
        known_cols.insert(preset.id.to_owned());
    }
    Ok(preset.id.to_owned())
}

// ============================================================================
// Scanning & Discovery
// ============================================================================

pub fn scan_lectures(root: &Path) -> Result<Vec<ScannedLectureInfo>, String> {
    if !root.is_dir() {
        return Err(format!(
            "lectures root directory does not exist: {}",
            root.display()
        ));
    }
    let mut dirs: Vec<PathBuf> = fs::read_dir(root)
        .map_err(|e| format!("failed reading {}: {e}", root.display()))?
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| p.is_dir())
        .collect();
    dirs.sort();

    let mut out = Vec::new();
    for dir in dirs {
        let slug = match dir.file_name().and_then(|s| s.to_str()) {
            Some(name)
                if !name.starts_with('.')
                    && !name.starts_with('_')
                    && name != "skills"
                    && name != "uploaded" =>
            {
                name.to_owned()
            }
            _ => continue,
        };
        let mp4s = discover_episode_mp4s(&dir);
        if mp4s.is_empty() {
            continue;
        }
        let tl_files = discover_tl_files(&dir);
        let has_script = dir.join("tts").join("script.json").is_file();
        let timeline_source = if !tl_files.is_empty() {
            format!("build/tl*.json ({})", tl_files.len())
        } else if has_script {
            "tts/script.json + video/*.srt".to_owned()
        } else {
            "video-only".to_owned()
        };
        let companion_docs: Vec<String> = discover_companion_markdowns(&dir)
            .into_iter()
            .filter_map(|p| p.file_name().and_then(|s| s.to_str()).map(str::to_owned))
            .collect();
        let desc_meta = parse_desc_markdown(&dir);
        let title_hint = desc_meta
            .recommended_title
            .as_deref()
            .or_else(|| {
                mp4s.first()
                    .and_then(|p| p.file_stem())
                    .and_then(|s| s.to_str())
            })
            .unwrap_or("");
        let suggested_collection = classify_preset(&slug, title_hint, &desc_meta.tags)
            .id
            .to_owned();

        out.push(ScannedLectureInfo {
            slug,
            dir: dir.display().to_string(),
            episode_count: mp4s.len(),
            videos: mp4s
                .iter()
                .filter_map(|p| p.file_name().and_then(|s| s.to_str()).map(str::to_owned))
                .collect(),
            timeline_source,
            companion_docs,
            suggested_collection,
        });
    }
    Ok(out)
}

fn is_spatial_vr_variant(stem: &str) -> bool {
    let lower = stem.to_ascii_lowercase();
    lower.contains("_180_lr")
        || lower.contains("_3d_lr")
        || lower.contains("_sbs")
        || lower.contains("vr180")
        || stem.contains("空间视频")
}

fn discover_episode_mp4s(lecture_dir: &Path) -> Vec<PathBuf> {
    let video_dir = lecture_dir.join("video");
    let Ok(entries) = fs::read_dir(&video_dir) else {
        return Vec::new();
    };
    let mut mp4s: Vec<PathBuf> = entries
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| {
            p.is_file()
                && p.extension()
                    .and_then(|s| s.to_str())
                    .is_some_and(|ext| ext.eq_ignore_ascii_case("mp4"))
                && p.file_stem()
                    .and_then(|s| s.to_str())
                    .is_some_and(|stem| !stem.contains("_part") && !stem.starts_with('.'))
        })
        .collect();
    let standard_2d: Vec<PathBuf> = mp4s
        .iter()
        .filter(|p| {
            p.file_stem()
                .and_then(|s| s.to_str())
                .is_some_and(|stem| !is_spatial_vr_variant(stem))
        })
        .cloned()
        .collect();
    if !standard_2d.is_empty() {
        mp4s = standard_2d;
    }
    mp4s.sort_by_key(|p| episode_sort_key(p));
    mp4s
}

fn episode_sort_key(path: &Path) -> (usize, String) {
    let stem = path
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("")
        .to_owned();
    let ord = extract_episode_number(&stem).unwrap_or(999);
    (ord, stem)
}

fn extract_episode_number(text: &str) -> Option<usize> {
    if text.contains("上集") || text.contains("上篇") {
        return Some(1);
    }
    if text.contains("下集") || text.contains("下篇") {
        return Some(2);
    }
    for (pat, num) in [
        ("第1集", 1),
        ("第2集", 2),
        ("第3集", 3),
        ("第4集", 4),
        ("第5集", 5),
        ("第6集", 6),
        ("第7集", 7),
        ("第8集", 8),
        ("第一集", 1),
        ("第二集", 2),
        ("第三集", 3),
        ("第四集", 4),
        ("第五集", 5),
        ("EP01", 1),
        ("EP02", 2),
        ("EP03", 3),
        ("EP04", 4),
        ("EP05", 5),
        ("ep01", 1),
        ("ep02", 2),
        ("ep03", 3),
        ("ep04", 4),
        ("ep05", 5),
        ("_e1", 1),
        ("_e2", 2),
    ] {
        if text.contains(pat) {
            return Some(num);
        }
    }
    None
}

fn discover_tl_files(lecture_dir: &Path) -> Vec<PathBuf> {
    let build_dir = lecture_dir.join("build");
    let Ok(entries) = fs::read_dir(&build_dir) else {
        return Vec::new();
    };
    let mut files: Vec<PathBuf> = entries
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| {
            p.is_file()
                && p.file_name()
                    .and_then(|s| s.to_str())
                    .is_some_and(|n| n.starts_with("tl") && n.ends_with(".json"))
        })
        .collect();
    files.sort();
    files
}

fn discover_companion_markdowns(lecture_dir: &Path) -> Vec<PathBuf> {
    let Ok(entries) = fs::read_dir(lecture_dir) else {
        return Vec::new();
    };
    let mut all_md: Vec<PathBuf> = entries
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| {
            p.is_file()
                && p.extension()
                    .and_then(|s| s.to_str())
                    .is_some_and(|ext| ext.eq_ignore_ascii_case("md"))
                && p.file_name()
                    .and_then(|s| s.to_str())
                    .is_some_and(|n| !n.eq_ignore_ascii_case("GLOSSARY.md"))
        })
        .collect();
    all_md.sort();
    let non_readme: Vec<PathBuf> = all_md
        .iter()
        .filter(|p| {
            p.file_name()
                .and_then(|s| s.to_str())
                .is_some_and(|n| !n.eq_ignore_ascii_case("README.md"))
        })
        .cloned()
        .collect();
    if non_readme.is_empty() {
        all_md
    } else {
        non_readme
    }
}

fn find_episode_cover(lecture_dir: &Path, mp4_stem: &str, ep_num: usize, total_eps: usize) -> Option<PathBuf> {
    let video_dir = lecture_dir.join("video");
    let entries = fs::read_dir(&video_dir).ok()?;
    let mut pngs: Vec<PathBuf> = entries
        .filter_map(|e| e.ok().map(|x| x.path()))
        .filter(|p| {
            p.is_file()
                && p.extension()
                    .and_then(|s| s.to_str())
                    .is_some_and(|ext| ext.eq_ignore_ascii_case("png") || ext.eq_ignore_ascii_case("jpg"))
        })
        .collect();
    pngs.sort();

    let prefers_16x9: Vec<PathBuf> = pngs
        .iter()
        .filter(|p| {
            p.file_name()
                .and_then(|s| s.to_str())
                .is_some_and(|n| n.contains("16x9"))
        })
        .cloned()
        .collect();
    let pool = if prefers_16x9.is_empty() { &pngs } else { &prefers_16x9 };

    if total_eps > 1 {
        if mp4_stem.contains("上集")
            && let Some(p) = pool.iter().find(|p| {
                p.file_name()
                    .and_then(|s| s.to_str())
                    .is_some_and(|n| n.contains("上集"))
            })
        {
            return Some(p.clone());
        }
        if mp4_stem.contains("下集")
            && let Some(p) = pool.iter().find(|p| {
                p.file_name()
                    .and_then(|s| s.to_str())
                    .is_some_and(|n| n.contains("下集"))
            })
        {
            return Some(p.clone());
        }
        let ep_token = format!("第{ep_num}集");
        if let Some(p) = pool.iter().find(|p| {
            p.file_name()
                .and_then(|s| s.to_str())
                .is_some_and(|n| n.contains(&ep_token))
        }) {
            return Some(p.clone());
        }
    }

    pool.iter()
        .find(|p| {
            p.file_name()
                .and_then(|s| s.to_str())
                .is_some_and(|n| n == "封面_16x9.png")
        })
        .cloned()
        .or_else(|| pool.first().cloned())
}

// ============================================================================
// Parsing `标题与描述.md`, Companion Handbooks, `tl*.json`, and `script.json` + `.srt`
// ============================================================================

fn parse_desc_markdown(lecture_dir: &Path) -> ParsedDescMeta {
    let desc_path = lecture_dir.join("video").join("标题与描述.md");
    let Ok(raw) = fs::read_to_string(&desc_path) else {
        return ParsedDescMeta::default();
    };

    let mut meta = ParsedDescMeta {
        raw_markdown: raw.trim().to_owned(),
        ..Default::default()
    };

    let mut in_title_section = false;
    let mut in_intro_section = false;
    let mut intro_lines: Vec<String> = Vec::new();

    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.starts_with('#') && !trimmed.starts_with("# ") && !trimmed.contains("##") {
            // Line of hashtags like `#tag1 #tag2 #tag3`
            extract_hashtags(trimmed, &mut meta.tags);
            continue;
        }
        if trimmed.contains('#') && (trimmed.starts_with("标签") || trimmed.starts_with("**标签") || trimmed.starts_with("- 标签")) {
            extract_hashtags(trimmed, &mut meta.tags);
        }

        if let Some(h) = trimmed.strip_prefix("# ")
            && meta.recommended_title.is_none()
            && !h.contains("标题与简介")
            && !h.contains("标题与描述")
            && !h.contains("发布参考")
            && !h.contains("发布文案")
        {
            let clean_h = clean_md_inline(h)
                .trim_end_matches("视频标题与描述")
                .trim_end_matches("标题与简介")
                .trim_end_matches("发布文案")
                .trim()
                .trim_matches(|c| c == '—' || c == '-' || c == '·' || c == '：' || c == ':')
                .trim()
                .to_owned();
            if !clean_h.is_empty() && clean_h != "视频标题与描述" && clean_h != "标题与描述" {
                meta.recommended_title = Some(clean_h);
            }
        }

        if trimmed.starts_with("## ") || trimmed.starts_with("### ") {
            let h_lower = trimmed.to_ascii_lowercase();
            in_title_section = trimmed.contains("标题") || h_lower.contains("title");
            in_intro_section = trimmed.contains("简介")
                || trimmed.contains("摘要")
                || trimmed.contains("导读")
                || trimmed.contains("说明");
            if trimmed.contains("标签") {
                in_title_section = false;
                in_intro_section = false;
            }
            continue;
        }

        if in_title_section && meta.recommended_title.is_none() {
            let candidate = trimmed
                .trim_start_matches(|c: char| {
                    c == '-' || c == '*' || c.is_ascii_digit() || c == '.' || c.is_whitespace()
                })
                .trim();
            if !candidate.is_empty() {
                // Strip trailing notes like `（主推）` or `(推荐)`
                let clean = clean_md_inline(candidate);
                let clean = clean
                    .trim_start_matches("主标题：")
                    .trim_start_matches("主推：")
                    .trim_start_matches("推荐：")
                    .split("（主推")
                    .next()
                    .unwrap_or(&clean)
                    .trim()
                    .trim_matches(|c| c == '“' || c == '”' || c == '"')
                    .trim()
                    .to_owned();
                if clean.chars().count() >= 4 {
                    meta.recommended_title = Some(clean);
                }
            }
        } else if in_intro_section && !trimmed.is_empty() && !trimmed.starts_with("```") {
            if !trimmed.starts_with("00:") && !trimmed.starts_with("- 00:") {
                intro_lines.push(clean_md_inline(trimmed));
            }
        }

        // Also scan any hashtag tokens (including backticked `#tag`)
        if trimmed
            .split_whitespace()
            .filter(|w| w.trim_matches(|c| c == '`' || c == '*').starts_with('#'))
            .count()
            >= 2
        {
            extract_hashtags(trimmed, &mut meta.tags);
        }
    }

    if !intro_lines.is_empty() {
        let joined = intro_lines.join(" ");
        let concise = truncate_chars(&joined, 180);
        if !concise.is_empty() {
            meta.summary_hook = Some(concise);
        }
    }

    meta
}

fn extract_hashtags(line: &str, out: &mut Vec<String>) {
    for tok in line.split(|c: char| c.is_whitespace() || c == '、' || c == ',' || c == '，') {
        let unwrapped = tok.trim_matches(|c: char| c == '`' || c == '*' || c == ';');
        if let Some(tag) = unwrapped.strip_prefix('#') {
            let clean = tag
                .trim_matches(|c: char| c == '#' || c == '`' || c == '*' || c == ';')
                .trim();
            if !clean.is_empty()
                && clean.chars().count() <= 24
                && !out.iter().any(|x| x.eq_ignore_ascii_case(clean))
            {
                out.push(clean.to_owned());
            }
        }
    }
}

fn clean_md_inline(s: &str) -> String {
    s.replace("**", "").replace('`', "").trim().to_owned()
}

fn truncate_chars(s: &str, max_chars: usize) -> String {
    let mut out = String::new();
    for (idx, ch) in s.chars().enumerate() {
        if idx >= max_chars {
            out.push('…');
            break;
        }
        out.push(ch);
    }
    out
}

fn humanize_mp4_stem(stem: &str) -> String {
    stem.replace('_', " · ")
}

fn fmt_mm_ss(sec: f64) -> String {
    let total = sec.max(0.0).floor() as u64;
    let mins = total / 60;
    let rem = total % 60;
    format!("{mins:02}:{rem:02}")
}

fn build_combined_notes(
    companion_docs: &[PathBuf],
    desc_meta: &ParsedDescMeta,
    include_companion_body: bool,
) -> String {
    let mut blocks: Vec<String> = Vec::new();

    if include_companion_body {
        for doc in companion_docs {
            if let Ok(content) = fs::read_to_string(doc) {
                let trimmed = content.trim();
                if !trimmed.is_empty() {
                    let fname = doc
                        .file_name()
                        .and_then(|s| s.to_str())
                        .unwrap_or("配套讲义.md");
                    blocks.push(format!("📚 配套深度讲义（{fname}）\n\n{trimmed}"));
                }
            }
        }
    }

    if !desc_meta.raw_markdown.is_empty() {
        blocks.push(format!(
            "🎬 视频章节与参考资料（标题与描述.md）\n\n{}",
            desc_meta.raw_markdown
        ));
    }

    blocks.join("\n\n────────────────────────────────────────\n\n")
}

fn parse_sections_from_tl(tl: &TlDoc, duration_sec: f64, scene_granularity: bool) -> Vec<ParsedSection> {
    let eff_total = if duration_sec > 1.0 {
        duration_sec
    } else if tl.total > 1.0 {
        tl.total
    } else {
        600.0
    };
    let mut sections = Vec::new();

    for (s_idx, scene) in tl.scenes.iter().enumerate() {
        let act_num = if scene.index > 0 || s_idx == 0 {
            scene.index + 1
        } else {
            s_idx + 1
        };
        let act_title = clean_act_title(&scene.title, act_num);
        if scene.beats.is_empty() {
            continue;
        }

        if scene_granularity {
            let start_sec = scene.start.max(0.0);
            let end_sec = (scene.start + scene.duration.max(5.0)).min(eff_total);
            let mid_beat = &scene.beats[scene.beats.len() / 2];
            let sample_sec = clamp_sample_sec(mid_beat.s + mid_beat.d * 0.72, eff_total);
            let bullets: Vec<String> = scene
                .beats
                .iter()
                .map(|b| {
                    format!(
                        "[{}] {}",
                        fmt_mm_ss(b.s),
                        first_sentence_preview(&b.text, 66)
                    )
                })
                .collect();
            let narration = scene
                .beats
                .iter()
                .map(|b| b.text.trim())
                .filter(|t| !t.is_empty())
                .collect::<Vec<_>>()
                .join("\n\n");
            sections.push(ParsedSection {
                act_num,
                act_title,
                part_idx: 0,
                part_total: 1,
                start_sec,
                end_sec,
                sample_sec,
                bullets,
                narration,
            });
        } else {
            let part_total = scene.beats.len();
            for (b_idx, beat) in scene.beats.iter().enumerate() {
                if beat.text.trim().is_empty() {
                    continue;
                }
                let start_sec = beat.s.max(0.0);
                let end_sec = (beat.s + beat.d.max(2.0)).min(eff_total);
                let sample_sec = clamp_sample_sec(beat.s + beat.d * 0.72, eff_total);
                sections.push(ParsedSection {
                    act_num,
                    act_title: act_title.clone(),
                    part_idx: b_idx,
                    part_total,
                    start_sec,
                    end_sec,
                    sample_sec,
                    bullets: Vec::new(),
                    narration: beat.text.trim().to_owned(),
                });
            }
        }
    }

    sections
}

fn clean_act_title(raw: &str, _act_num: usize) -> String {
    let trimmed = raw.trim();
    // Strip leading `01 ` or `Act 1:` prefixes so we don't duplicate numbering
    let stripped = if let Some((first, rest)) = trimmed.split_once(' ')
        && first.len() <= 3
        && first.chars().all(|c| c.is_ascii_digit())
    {
        rest.trim()
    } else {
        trimmed
    };
    if stripped.is_empty() {
        trimmed.to_owned()
    } else {
        stripped.to_owned()
    }
}

fn clamp_sample_sec(t: f64, duration: f64) -> f64 {
    let max_t = (duration - 0.6).max(0.2);
    t.clamp(0.2, max_t)
}

fn first_sentence_preview(text: &str, max_chars: usize) -> String {
    let first = text
        .split(['。', '？', '！', '?', '!'])
        .next()
        .unwrap_or(text)
        .trim();
    truncate_chars(first, max_chars)
}

fn normalize_for_align(s: &str) -> String {
    s.chars()
        .filter(|c| c.is_alphanumeric() || ('\u{4e00}'..='\u{9fff}').contains(c))
        .flat_map(|c| c.to_lowercase())
        .collect()
}

fn parse_srt_cues(srt_path: &Path) -> Vec<SrtCue> {
    let Ok(raw) = fs::read_to_string(srt_path) else {
        return Vec::new();
    };
    let mut cues = Vec::new();
    for block in raw.replace("\r\n", "\n").split("\n\n") {
        let lines: Vec<&str> = block.lines().map(str::trim).filter(|l| !l.is_empty()).collect();
        if lines.len() < 2 {
            continue;
        }
        let time_line_idx = if lines[0].contains("-->") { 0 } else { 1 };
        if time_line_idx >= lines.len() || !lines[time_line_idx].contains("-->") {
            continue;
        }
        let Some((lhs, rhs)) = lines[time_line_idx].split_once("-->") else {
            continue;
        };
        let (Some(start_sec), Some(end_sec)) = (parse_srt_ts(lhs), parse_srt_ts(rhs)) else {
            continue;
        };
        let text = lines[time_line_idx + 1..].join("");
        let norm_text = normalize_for_align(&text);
        if !norm_text.is_empty() {
            cues.push(SrtCue {
                start_sec,
                end_sec,
                norm_text,
            });
        }
    }
    cues
}

fn parse_srt_ts(raw: &str) -> Option<f64> {
    let clean = raw.trim().replace(',', ".");
    let parts: Vec<&str> = clean.split(':').collect();
    if parts.len() != 3 {
        return None;
    }
    let h: f64 = parts[0].parse().ok()?;
    let m: f64 = parts[1].parse().ok()?;
    let s: f64 = parts[2].parse().ok()?;
    Some(h * 3600.0 + m * 60.0 + s)
}

fn parse_sections_from_script_and_srt(
    acts: &[ScriptAct],
    srt_cues: &[SrtCue],
    duration_sec: f64,
    scene_granularity: bool,
) -> Vec<ParsedSection> {
    let eff_total = if duration_sec > 1.0 {
        duration_sec
    } else {
        srt_cues.last().map(|c| c.end_sec + 2.0).unwrap_or(600.0)
    };

    // Flatten all beats first to align monotonically against SRT cues
    struct FlatBeat {
        act_num: usize,
        act_title: String,
        part_idx: usize,
        part_total: usize,
        text: String,
        char_weight: f64,
        matched_start: Option<f64>,
    }

    let mut flat: Vec<FlatBeat> = Vec::new();
    let mut cue_cursor = 0usize;

    for (a_idx, act) in acts.iter().enumerate() {
        let act_num = a_idx + 1;
        let raw_title = if !act.title.trim().is_empty() {
            act.title.trim()
        } else {
            act.chapter.trim()
        };
        let act_title = clean_act_title(raw_title, act_num);
        let valid_beats: Vec<&String> = act.beats.iter().filter(|b| !b.trim().is_empty()).collect();
        let part_total = valid_beats.len();

        for (b_idx, beat_text) in valid_beats.into_iter().enumerate() {
            let norm_beat = normalize_for_align(beat_text);
            let prefix: String = norm_beat.chars().take(10).collect();
            let short_prefix: String = norm_beat.chars().take(6).collect();
            let mut matched_start = None;

            if !short_prefix.is_empty() && cue_cursor < srt_cues.len() {
                let search_end = (cue_cursor + 80).min(srt_cues.len());
                for idx in cue_cursor..search_end {
                    let combined = if idx + 1 < srt_cues.len() {
                        format!("{}{}", srt_cues[idx].norm_text, srt_cues[idx + 1].norm_text)
                    } else {
                        srt_cues[idx].norm_text.clone()
                    };
                    if (!prefix.is_empty() && combined.starts_with(&prefix))
                        || combined.starts_with(&short_prefix)
                        || norm_beat.starts_with(&srt_cues[idx].norm_text)
                    {
                        matched_start = Some(srt_cues[idx].start_sec);
                        cue_cursor = idx + 1;
                        break;
                    }
                }
            }

            flat.push(FlatBeat {
                act_num,
                act_title: act_title.clone(),
                part_idx: b_idx,
                part_total,
                text: beat_text.trim().to_owned(),
                char_weight: (beat_text.chars().count().max(10)) as f64,
                matched_start,
            });
        }
    }

    if flat.is_empty() {
        return Vec::new();
    }

    // Interpolate any missing timestamps smoothly between anchors (or across [0.0, eff_total])
    if flat[0].matched_start.is_none() {
        flat[0].matched_start = Some(srt_cues.first().map(|c| c.start_sec).unwrap_or(0.0));
    }
    let n = flat.len();
    let mut i = 0usize;
    while i < n {
        if flat[i].matched_start.is_some() {
            i += 1;
            continue;
        }
        let prev_idx = i - 1;
        let prev_t = flat[prev_idx].matched_start.unwrap_or(0.0);
        let mut next_anchor = i;
        while next_anchor < n && flat[next_anchor].matched_start.is_none() {
            next_anchor += 1;
        }
        let end_t = if next_anchor < n {
            flat[next_anchor].matched_start.unwrap_or(eff_total)
        } else {
            eff_total
        };
        let span_end = next_anchor.min(n);
        let total_w: f64 = flat[prev_idx..span_end].iter().map(|b| b.char_weight).sum();
        let mut acc_w = 0.0;
        for j in prev_idx..span_end {
            if j > prev_idx {
                let frac = if total_w > 0.0 { acc_w / total_w } else { 0.0 };
                flat[j].matched_start = Some(prev_t + (end_t - prev_t).max(1.0) * frac);
            }
            acc_w += flat[j].char_weight;
        }
        i = span_end;
    }

    let mut beat_sections = Vec::with_capacity(n);
    for idx in 0..n {
        let start_sec = flat[idx].matched_start.unwrap_or(0.0).max(0.0);
        let end_sec = if idx + 1 < n {
            flat[idx + 1]
                .matched_start
                .unwrap_or(eff_total)
                .max(start_sec + 2.0)
                .min(eff_total)
        } else {
            eff_total.max(start_sec + 2.0)
        };
        let dur = (end_sec - start_sec).max(2.0);
        let sample_sec = clamp_sample_sec(start_sec + dur * 0.68, eff_total);
        beat_sections.push(ParsedSection {
            act_num: flat[idx].act_num,
            act_title: flat[idx].act_title.clone(),
            part_idx: flat[idx].part_idx,
            part_total: flat[idx].part_total,
            start_sec,
            end_sec,
            sample_sec,
            bullets: Vec::new(),
            narration: flat[idx].text.clone(),
        });
    }

    if !scene_granularity {
        return beat_sections;
    }

    // Group by `act_num` if `scene_granularity` requested
    let mut grouped: Vec<ParsedSection> = Vec::new();
    for b in beat_sections {
        if let Some(last) = grouped.last_mut()
            && last.act_num == b.act_num
        {
            last.end_sec = b.end_sec;
            last.bullets.push(format!(
                "[{}] {}",
                fmt_mm_ss(b.start_sec),
                first_sentence_preview(&b.narration, 66)
            ));
            last.narration.push_str("\n\n");
            last.narration.push_str(&b.narration);
            continue;
        }
        let bullet = format!(
            "[{}] {}",
            fmt_mm_ss(b.start_sec),
            first_sentence_preview(&b.narration, 66)
        );
        grouped.push(ParsedSection {
            act_num: b.act_num,
            act_title: b.act_title,
            part_idx: 0,
            part_total: 1,
            start_sec: b.start_sec,
            end_sec: b.end_sec,
            sample_sec: b.sample_sec,
            bullets: vec![bullet],
            narration: b.narration,
        });
    }
    grouped
}

// ============================================================================
// Parallel FFmpeg Slide Keyframe Extraction
// ============================================================================

fn extract_frames_parallel(jobs: Vec<FrameJob>, refresh_frames: bool) -> usize {
    let pending: Vec<FrameJob> = jobs
        .into_iter()
        .filter(|j| refresh_frames || !j.dest_path.is_file())
        .collect();
    if pending.is_empty() {
        return 0;
    }
    let ffmpeg = ffmpeg_bin();
    if Command::new(ffmpeg).arg("-version").output().is_err() {
        return 0;
    }

    let worker_count = pending.len().min(8);
    let queue = Mutex::new(pending.into_iter());
    let extracted = std::sync::atomic::AtomicUsize::new(0);

    std::thread::scope(|s| {
        for _ in 0..worker_count {
            let q_ref = &queue;
            let count_ref = &extracted;
            s.spawn(move || {
                loop {
                    let job_opt = {
                        let Ok(mut guard) = q_ref.lock() else {
                            break;
                        };
                        guard.next()
                    };
                    let Some(job) = job_opt else {
                        break;
                    };
                    let ts_str = format!("{:.3}", job.sample_sec);
                    let ok = Command::new(ffmpeg)
                        .args(["-nostdin", "-y", "-v", "error", "-ss", &ts_str, "-i"])
                        .arg(&job.video_path)
                        .args(["-vf", "scale=1280:-2", "-frames:v", "1", "-q:v", "3"])
                        .arg(&job.dest_path)
                        .status()
                        .map(|st| st.success() && job.dest_path.is_file())
                        .unwrap_or(false);
                    if ok {
                        count_ref.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                    }
                }
            });
        }
    });

    extracted.load(std::sync::atomic::Ordering::Relaxed)
}

// ============================================================================
// Core Single-Project & Batch Importer
// ============================================================================

pub fn import_lecture_dir(
    client: &BackendClient,
    lecture_dir: &Path,
    opts: &ImportOptions,
    known_cols: &mut HashSet<String>,
) -> Result<ImportedLectureSummary, String> {
    if !lecture_dir.is_dir() {
        return Err(format!(
            "lecture directory does not exist: {}",
            lecture_dir.display()
        ));
    }
    let canonical_dir = lecture_dir
        .canonicalize()
        .unwrap_or_else(|_| lecture_dir.to_path_buf());
    let slug = canonical_dir
        .file_name()
        .and_then(|s| s.to_str())
        .map(sanitize_slug)
        .ok_or_else(|| format!("invalid lecture directory name: {}", lecture_dir.display()))?;

    let mp4s = discover_episode_mp4s(&canonical_dir);
    if mp4s.is_empty() {
        return Err(format!(
            "no rendered full .mp4 found inside {}/video/ (run `render.py` first)",
            canonical_dir.display()
        ));
    }

    let desc_meta = parse_desc_markdown(&canonical_dir);
    let companion_docs = discover_companion_markdowns(&canonical_dir);

    let first_stem = mp4s[0]
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or(&slug);
    let title_hint = desc_meta
        .recommended_title
        .as_deref()
        .unwrap_or(first_stem);

    let collection_id = ensure_collection_exists(
        client,
        opts.collection.as_deref(),
        &slug,
        title_hint,
        &desc_meta.tags,
        known_cols,
    )?;

    // Preload `tl*.json` docs and optional `tts/script.json`
    let tl_docs: Vec<TlDoc> = discover_tl_files(&canonical_dir)
        .into_iter()
        .filter_map(|p| {
            fs::read_to_string(&p)
                .ok()
                .and_then(|raw| serde_json::from_str::<TlDoc>(&raw).ok())
        })
        .collect();

    let script_acts: Vec<ScriptAct> = fs::read_to_string(canonical_dir.join("tts").join("script.json"))
        .ok()
        .and_then(|raw| serde_json::from_str::<Vec<ScriptAct>>(&raw).ok())
        .unwrap_or_default();
    let has_multi_script_eps = script_acts
        .iter()
        .filter_map(|a| a.ep)
        .collect::<HashSet<_>>()
        .len()
        > 1;

    let base_card_id = opts
        .explicit_id
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .map(sanitize_slug)
        .unwrap_or_else(|| slug.clone());

    let mut tags = desc_meta.tags.clone();
    if !tags.iter().any(|t| t == "视频讲义") {
        tags.push("视频讲义".into());
    }

    let is_multi_ep = mp4s.len() > 1;
    let mut created_card_ids = Vec::new();
    let mut total_sections = 0usize;
    let mut total_extracted_frames = 0usize;

    // For multi-episode series folders, create a clean series overview parent card first
    if is_multi_ep {
        let series_title = desc_meta
            .recommended_title
            .clone()
            .unwrap_or_else(|| {
                let prefix = first_stem.split('_').next().unwrap_or(&slug);
                format!("《{prefix}》全 {} 集图文视频系列", mp4s.len())
            });
        let ep_list_md: Vec<String> = mp4s
            .iter()
            .enumerate()
            .map(|(i, p)| {
                let st = p.file_stem().and_then(|s| s.to_str()).unwrap_or("episode");
                format!("{}. **{}**", i + 1, humanize_mp4_stem(st))
            })
            .collect();
        let series_body = format!(
            "本专题共包含 **{} 集** 完整合成视频与逐幕图文阅读页（点击下方子知识点即可进入任意一集阅读图文长卷并同步定位视频）：\n\n{}\n\n{}",
            mp4s.len(),
            ep_list_md.join("\n"),
            build_combined_notes(&companion_docs, &desc_meta, !opts.omit_companion_notes)
        );
        let series_hook = desc_meta.summary_hook.clone().unwrap_or_else(|| {
            format!(
                "《{}》分集导览：按集展开图文并茂的幻灯片截图、完整讲稿与同步视频",
                series_title
            )
        });

        let root_card = client.create_card(CreateCardReq {
            id: Some(base_card_id.clone()),
            collection_id: collection_id.clone(),
            parent_id: opts.parent.clone(),
            related_ids: opts.related.clone(),
            question: Some(series_hook),
            notes: None,
            sort_order: Some(opts.order),
            date_key: None,
            source_url: None,
            title: series_title,
            source_agent: Some("minimalist-tech-video".into()),
            tags: tags.clone(),
            pinned: false,
            kind: "note".into(),
            markdown: Some(series_body),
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
        created_card_ids.push(root_card.id);
    }

    for (ep_idx, mp4_path) in mp4s.iter().enumerate() {
        let ep_num = extract_episode_number(
            mp4_path
                .file_stem()
                .and_then(|s| s.to_str())
                .unwrap_or(""),
        )
        .unwrap_or(ep_idx + 1);
        let mp4_stem = mp4_path
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or("lecture");

        let card_id = if is_multi_ep {
            format!("{base_card_id}-ep{:02}", ep_idx + 1)
        } else {
            base_card_id.clone()
        };
        let parent_id = if is_multi_ep {
            Some(base_card_id.clone())
        } else {
            opts.parent.clone()
        };
        let sort_order = if is_multi_ep {
            ((ep_idx + 1) as i64) * 10
        } else {
            opts.order
        };

        let duration_sec = probe_video_duration_sec(mp4_path).unwrap_or(0.0);

        // Match timeline source for this episode
        let matched_tl = tl_docs
            .iter()
            .find(|t| !t.name.is_empty() && t.name == mp4_stem)
            .or_else(|| {
                if tl_docs.len() == 1 && !is_multi_ep {
                    tl_docs.first()
                } else {
                    tl_docs.iter().find(|t| t.ep == Some(ep_num))
                }
            });

        let parsed_sections = if let Some(tl) = matched_tl {
            parse_sections_from_tl(tl, duration_sec, opts.scene_granularity)
        } else if !script_acts.is_empty() {
            let ep_acts: Vec<ScriptAct> = if has_multi_script_eps {
                script_acts
                    .iter()
                    .filter(|a| a.ep.unwrap_or(1) == ep_num)
                    .cloned()
                    .collect()
            } else {
                script_acts.clone()
            };
            let srt_path = canonical_dir.join("video").join(format!("{mp4_stem}.srt"));
            let srt_cues = parse_srt_cues(&srt_path);
            parse_sections_from_script_and_srt(
                &ep_acts,
                &srt_cues,
                duration_sec,
                opts.scene_granularity,
            )
        } else {
            vec![ParsedSection {
                act_num: 1,
                act_title: humanize_mp4_stem(mp4_stem),
                part_idx: 0,
                part_total: 1,
                start_sec: 0.0,
                end_sec: duration_sec.max(10.0),
                sample_sec: 1.5,
                bullets: Vec::new(),
                narration: desc_meta
                    .summary_hook
                    .clone()
                    .unwrap_or_else(|| "完整视频讲义".into()),
            }]
        };

        // Link (or copy) MP4 + ingest 16:9 poster cover
        let cover_path = find_episode_cover(&canonical_dir, mp4_stem, ep_num, mp4s.len());
        let ingested_video = client.layout().link_or_ingest_lecture_video(
            mp4_path,
            cover_path.as_deref(),
            &card_id,
            opts.copy_video,
        )?;

        // Prepare keyframe extraction jobs into `.local-data/media/<card_id>-f01.jpg`
        let mut frame_jobs = Vec::new();
        let mut slide_rows = Vec::with_capacity(parsed_sections.len());

        for (sec_idx, sec) in parsed_sections.iter().enumerate() {
            let frame_filename = format!("{card_id}-f{:02}.jpg", sec_idx + 1);
            let frame_dest = client.layout().media_dir.join(&frame_filename);
            if !opts.skip_frames {
                frame_jobs.push(FrameJob {
                    video_path: mp4_path.clone(),
                    sample_sec: sec.sample_sec,
                    dest_path: frame_dest.clone(),
                });
            }

            let title = if sec.part_total <= 1 {
                format!("第 {} 幕 · {}", sec.act_num, sec.act_title)
            } else if sec.part_idx == 0 {
                format!(
                    "第 {} 幕 · {} (1/{})",
                    sec.act_num, sec.act_title, sec.part_total
                )
            } else {
                format!(
                    "第 {} 幕 ({}/{}) · {}",
                    sec.act_num,
                    sec.part_idx + 1,
                    sec.part_total,
                    sec.act_title
                )
            };
            let subtitle = format!(
                "{} – {}",
                fmt_mm_ss(sec.start_sec),
                fmt_mm_ss(sec.end_sec)
            );
            let image_rel_path = if opts.skip_frames {
                None
            } else {
                Some(frame_filename)
            };

            slide_rows.push(SlideItemRow {
                title,
                subtitle,
                bullets: sec.bullets.clone(),
                callout: String::new(),
                narration: sec.narration.clone(),
                image_rel_path,
                start_sec: Some(sec.start_sec),
            });
        }

        if !frame_jobs.is_empty() {
            total_extracted_frames += extract_frames_parallel(frame_jobs, opts.refresh_frames);
            // Clear image_rel_path on any slide whose frame failed to materialize
            for row in &mut slide_rows {
                if let Some(rel) = &row.image_rel_path
                    && !client.layout().media_dir.join(rel).is_file()
                {
                    row.image_rel_path = None;
                }
            }
        }

        let ep_title = if is_multi_ep {
            humanize_mp4_stem(mp4_stem)
        } else {
            desc_meta
                .recommended_title
                .clone()
                .unwrap_or_else(|| humanize_mp4_stem(mp4_stem))
        };

        let question_hook = desc_meta
            .summary_hook
            .clone()
            .or_else(|| {
                parsed_sections
                    .first()
                    .map(|s| first_sentence_preview(&s.narration, 140))
            })
            .unwrap_or_default();

        let notes = if is_multi_ep {
            // Series root already holds the full companion guide; keep episode notes focused
            if desc_meta.raw_markdown.is_empty() {
                None
            } else {
                Some(build_combined_notes(&[], &desc_meta, false))
            }
        } else {
            let combined =
                build_combined_notes(&companion_docs, &desc_meta, !opts.omit_companion_notes);
            (!combined.is_empty()).then_some(combined)
        };

        total_sections += slide_rows.len();

        let created = client.create_card(CreateCardReq {
            id: Some(card_id),
            collection_id: collection_id.clone(),
            parent_id,
            related_ids: if is_multi_ep {
                Vec::new()
            } else {
                opts.related.clone()
            },
            question: Some(question_hook),
            notes,
            sort_order: Some(sort_order),
            date_key: None,
            source_url: None,
            title: ep_title,
            source_agent: Some("minimalist-tech-video".into()),
            tags: tags.clone(),
            pinned: false,
            kind: "deck".into(),
            markdown: None,
            media_rel_path: Some(ingested_video.video_rel_path),
            poster_rel_path: ingested_video.poster_rel_path,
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
        created_card_ids.push(created.id);
    }

    Ok(ImportedLectureSummary {
        slug,
        collection_id,
        root_card_id: base_card_id,
        card_ids: created_card_ids,
        episode_count: mp4s.len(),
        total_sections,
        extracted_frames: total_extracted_frames,
    })
}

pub fn import_all_lectures(
    client: &BackendClient,
    root: &Path,
    collection_override: Option<String>,
    scene_granularity: bool,
    copy_video: bool,
    skip_frames: bool,
    refresh_frames: bool,
) -> Result<BatchImportReport, String> {
    let scanned = scan_lectures(root)?;
    let mut known_cols: HashSet<String> = client
        .list_collections()
        .unwrap_or_default()
        .into_iter()
        .map(|c| c.id)
        .collect();

    let mut collections_touched: Vec<String> = Vec::new();
    let mut items = Vec::with_capacity(scanned.len());
    let mut total_episodes = 0usize;
    let mut total_sections = 0usize;
    let mut extracted_frames = 0usize;

    for (idx, info) in scanned.iter().enumerate() {
        let opts = ImportOptions {
            collection: collection_override.clone(),
            parent: None,
            explicit_id: None,
            order: ((idx + 1) as i64) * 10,
            related: Vec::new(),
            scene_granularity,
            copy_video,
            skip_frames,
            refresh_frames,
            omit_companion_notes: false,
        };
        let summary = import_lecture_dir(client, Path::new(&info.dir), &opts, &mut known_cols)?;
        if !collections_touched.contains(&summary.collection_id) {
            collections_touched.push(summary.collection_id.clone());
        }
        total_episodes += summary.episode_count;
        total_sections += summary.total_sections;
        extracted_frames += summary.extracted_frames;
        items.push(summary);
    }

    // Automatically nest `<prefix>-ep01..N` folders under `<prefix>-master` when both exist
    let imported_slugs: Vec<String> = items.iter().map(|i| i.root_card_id.clone()).collect();
    for master_id in &imported_slugs {
        if let Some(prefix) = master_id.strip_suffix("-master") {
            let ep_prefix = format!("{prefix}-ep");
            let mut matching_eps: Vec<&str> = imported_slugs
                .iter()
                .map(String::as_str)
                .filter(|s| s.starts_with(&ep_prefix))
                .collect();
            matching_eps.sort();
            for (idx, ep_id) in matching_eps.into_iter().enumerate() {
                let _ = client.link_card(
                    ep_id,
                    LinkCardReq {
                        parent_id: Some(master_id.clone()),
                        clear_parent: false,
                        related_ids: None,
                        add_related_ids: None,
                        question: None,
                        notes: None,
                        sort_order: Some(((idx + 1) as i64) * 10),
                        date_key: None,
                        source_url: None,
                    },
                );
            }
        }
    }

    Ok(BatchImportReport {
        root: root.display().to_string(),
        imported_projects: items.len(),
        total_episodes,
        total_sections,
        extracted_frames,
        collections_touched,
        items,
    })
}
