use serde::{Deserialize, Serialize};

/// UnionID native sum type for `Collection.status`
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub enum CollectionStatus {
    Pinned,
    Active,
    Archived,
}

impl CollectionStatus {
    pub fn as_wire(&self) -> &'static str {
        match self {
            Self::Pinned => "pinned",
            Self::Active => "active",
            Self::Archived => "archived",
        }
    }

    pub fn from_wire(raw: &str) -> Result<Self, String> {
        match raw.trim().to_ascii_lowercase().as_str() {
            "pinned" => Ok(Self::Pinned),
            "active" | "" => Ok(Self::Active),
            "archived" => Ok(Self::Archived),
            other => Err(format!(
                "invalid collection status '{other}' (expected pinned | active | archived)"
            )),
        }
    }
}

fn default_collection_kind() -> String {
    "topic".to_owned()
}

pub fn normalize_collection_kind(raw: &str) -> String {
    if raw.trim().eq_ignore_ascii_case("news") {
        "news".to_owned()
    } else {
        "topic".to_owned()
    }
}

/// UnionID native product type for `collections` table
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CollectionRow {
    pub id: String,
    pub title: String,
    pub summary: String,
    pub topic: String,
    pub tags: Vec<String>,
    pub status: CollectionStatus,
    pub created_at_ms: i64,
    pub updated_at_ms: i64,
    #[serde(default = "default_collection_kind")]
    pub kind: String,
}

/// UnionID native product type for `SlideItem` (`m0003_slides_and_video`)
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SlideItemRow {
    pub title: String,
    pub subtitle: String,
    pub bullets: Vec<String>,
    pub callout: String,
    pub narration: String,
    pub image_rel_path: Option<String>,
    pub start_sec: Option<f64>,
}

/// UnionID native sum type for `Card.payload`
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub enum CardPayload {
    Note {
        markdown: String,
    },
    Image {
        media_rel_path: String,
        caption: String,
        alt_text: String,
    },
    Video {
        media_rel_path: String,
        poster_rel_path: Option<String>,
        caption: String,
    },
    HtmlFrame {
        frame_rel_path: String,
        height_px: i64,
        summary: String,
    },
    Link {
        url: String,
        domain: String,
        excerpt: String,
    },
    Deck {
        slides: Vec<SlideItemRow>,
        video_rel_path: Option<String>,
        poster_rel_path: Option<String>,
    },
}

/// UnionID native product type for `cards` table
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct CardRow {
    pub id: String,
    pub collection_id: String,
    pub title: String,
    pub source_agent: String,
    pub tags: Vec<String>,
    pub pinned: bool,
    pub payload: CardPayload,
    pub created_at_ms: i64,
    pub updated_at_ms: i64,
    pub parent_id: Option<String>,
    pub related_ids: Vec<String>,
    pub question: String,
    pub notes: String,
    pub sort_order: i64,
    #[serde(default)]
    pub date_key: String,
    #[serde(default)]
    pub source_url: String,
}

// ============================================================================
// Flat Wire DTOs shared with Calcit/Respo frontend & `--json` Agent CLI
// ============================================================================

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct CollectionDto {
    pub id: String,
    pub title: String,
    pub summary: String,
    pub topic: String,
    pub kind: String,
    pub tags: Vec<String>,
    pub status: String,
    pub card_count: i64,
    pub root_count: i64,
    pub created_at_ms: i64,
    pub updated_at_ms: i64,
}

impl CollectionDto {
    pub fn from_row(row: CollectionRow, card_count: i64, root_count: i64) -> Self {
        Self {
            id: row.id,
            title: row.title,
            summary: row.summary,
            topic: row.topic,
            kind: normalize_collection_kind(&row.kind),
            tags: row.tags,
            status: row.status.as_wire().to_owned(),
            card_count,
            root_count,
            created_at_ms: row.created_at_ms,
            updated_at_ms: row.updated_at_ms,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct SlideDto {
    pub title: String,
    pub subtitle: String,
    pub bullets: Vec<String>,
    pub callout: String,
    pub narration: String,
    pub image_url: String,
    pub has_start_sec: bool,
    pub start_sec: f64,
}

impl SlideDto {
    pub fn from_row(row: SlideItemRow) -> Self {
        Self {
            title: row.title,
            subtitle: row.subtitle,
            bullets: row.bullets,
            callout: row.callout,
            narration: row.narration,
            image_url: row
                .image_rel_path
                .filter(|p| !p.trim().is_empty())
                .map(|p| format!("/local-media/{}", p.trim_start_matches('/')))
                .unwrap_or_default(),
            has_start_sec: row.start_sec.is_some(),
            start_sec: row.start_sec.unwrap_or(0.0),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq)]
pub struct CardDto {
    pub id: String,
    pub collection_id: String,
    pub parent_id: String,
    pub related_ids: Vec<String>,
    pub question: String,
    pub notes: String,
    pub sort_order: i64,
    pub date_key: String,
    pub source_url: String,
    pub source_domain: String,
    pub child_count: i64,
    pub title: String,
    pub source_agent: String,
    pub tags: Vec<String>,
    pub pinned: bool,
    pub kind: String,
    pub markdown: String,
    pub media_url: String,
    pub poster_url: String,
    pub caption: String,
    pub alt_text: String,
    pub frame_url: String,
    pub height_px: i64,
    pub summary: String,
    pub link_url: String,
    pub domain: String,
    pub excerpt: String,
    pub slides: Vec<SlideDto>,
    pub created_at_ms: i64,
    pub updated_at_ms: i64,
}

impl CardDto {
    pub fn from_row(row: CardRow, child_count: i64) -> Self {
        let src_domain = if row.source_url.trim().is_empty() {
            String::new()
        } else {
            crate::store::extract_domain(&row.source_url)
        };
        let mut dto = Self {
            id: row.id,
            collection_id: row.collection_id,
            parent_id: row.parent_id.unwrap_or_default(),
            related_ids: row.related_ids,
            question: row.question,
            notes: row.notes,
            sort_order: row.sort_order,
            date_key: row.date_key,
            source_url: row.source_url,
            source_domain: src_domain,
            child_count,
            title: row.title,
            source_agent: row.source_agent,
            tags: row.tags,
            pinned: row.pinned,
            kind: String::new(),
            markdown: String::new(),
            media_url: String::new(),
            poster_url: String::new(),
            caption: String::new(),
            alt_text: String::new(),
            frame_url: String::new(),
            height_px: 420,
            summary: String::new(),
            link_url: String::new(),
            domain: String::new(),
            excerpt: String::new(),
            slides: Vec::new(),
            created_at_ms: row.created_at_ms,
            updated_at_ms: row.updated_at_ms,
        };
        match row.payload {
            CardPayload::Note { markdown } => {
                dto.kind = "note".into();
                dto.markdown = markdown;
            }
            CardPayload::Image {
                media_rel_path,
                caption,
                alt_text,
            } => {
                dto.kind = "image".into();
                dto.media_url = format!("/local-media/{}", media_rel_path.trim_start_matches('/'));
                dto.caption = caption;
                dto.alt_text = alt_text;
            }
            CardPayload::Video {
                media_rel_path,
                poster_rel_path,
                caption,
            } => {
                dto.kind = "video".into();
                dto.media_url = format!("/local-media/{}", media_rel_path.trim_start_matches('/'));
                dto.poster_url = poster_rel_path
                    .filter(|p| !p.trim().is_empty())
                    .map(|p| format!("/local-media/{}", p.trim_start_matches('/')))
                    .unwrap_or_default();
                dto.caption = caption;
            }
            CardPayload::HtmlFrame {
                frame_rel_path,
                height_px,
                summary,
            } => {
                dto.kind = "frame".into();
                dto.frame_url = format!("/local-frames/{}", frame_rel_path.trim_start_matches('/'));
                dto.height_px = height_px.clamp(160, 1400);
                dto.summary = summary;
            }
            CardPayload::Link {
                url,
                domain,
                excerpt,
            } => {
                dto.kind = "link".into();
                if dto.source_url.is_empty() {
                    dto.source_url = url.clone();
                }
                if dto.source_domain.is_empty() {
                    dto.source_domain = domain.clone();
                }
                dto.link_url = url;
                dto.domain = domain;
                dto.excerpt = excerpt;
            }
            CardPayload::Deck {
                slides,
                video_rel_path,
                poster_rel_path,
            } => {
                dto.kind = "deck".into();
                dto.slides = slides.into_iter().map(SlideDto::from_row).collect();
                dto.media_url = video_rel_path
                    .filter(|p| !p.trim().is_empty())
                    .map(|p| format!("/local-media/{}", p.trim_start_matches('/')))
                    .unwrap_or_default();
                dto.poster_url = poster_rel_path
                    .filter(|p| !p.trim().is_empty())
                    .map(|p| format!("/local-media/{}", p.trim_start_matches('/')))
                    .unwrap_or_default();
            }
        }
        dto
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StatsDto {
    pub total_collections: i64,
    pub news_channels: i64,
    pub total_cards: i64,
    pub news_items: i64,
    pub root_cards: i64,
    pub note_cards: i64,
    pub image_cards: i64,
    pub video_cards: i64,
    pub frame_cards: i64,
    pub link_cards: i64,
    pub deck_cards: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WorkspaceSnapshotDto {
    pub revision: i64,
    pub collections: Vec<CollectionDto>,
    pub cards: Vec<CardDto>,
    pub stats: StatsDto,
    pub data_dir: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RevisionDto {
    pub revision: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HealthDto {
    pub ok: bool,
    pub service: String,
    pub database: String,
    pub schema_revision: u64,
    pub schema_hash: String,
    pub data_dir: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateCollectionReq {
    #[serde(default)]
    pub id: Option<String>,
    pub title: String,
    #[serde(default)]
    pub summary: String,
    #[serde(default)]
    pub topic: String,
    #[serde(default)]
    pub kind: Option<String>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub status: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateCollectionStatusReq {
    pub status: String,
}

/// JSON input item accepted by `card add-deck --slides-file deck.json`
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SlideInputItem {
    pub title: String,
    #[serde(default)]
    pub subtitle: String,
    #[serde(default)]
    pub bullets: Vec<String>,
    #[serde(default)]
    pub callout: String,
    #[serde(default)]
    pub narration: String,
    /// Local image path on disk (CLI automatically ingests it into `.local-data/media/`)
    #[serde(default)]
    pub image_file: Option<String>,
    /// Already-ingested relative media filename under `.local-data/media/`
    #[serde(default)]
    pub image_rel_path: Option<String>,
    /// Optional chapter timestamp (in seconds) in the accompanying synthesized video
    #[serde(default)]
    pub start_sec: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(untagged)]
pub enum SlideDeckFileSpec {
    Array(Vec<SlideInputItem>),
    Object { slides: Vec<SlideInputItem> },
}

impl SlideDeckFileSpec {
    pub fn into_slides(self) -> Vec<SlideInputItem> {
        match self {
            Self::Array(items) => items,
            Self::Object { slides } => slides,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CreateCardReq {
    #[serde(default)]
    pub id: Option<String>,
    pub collection_id: String,
    #[serde(default)]
    pub parent_id: Option<String>,
    #[serde(default)]
    pub related_ids: Vec<String>,
    #[serde(default)]
    pub question: Option<String>,
    #[serde(default)]
    pub notes: Option<String>,
    #[serde(default)]
    pub sort_order: Option<i64>,
    #[serde(default)]
    pub date_key: Option<String>,
    #[serde(default)]
    pub source_url: Option<String>,
    pub title: String,
    #[serde(default)]
    pub source_agent: Option<String>,
    #[serde(default)]
    pub tags: Vec<String>,
    #[serde(default)]
    pub pinned: bool,
    pub kind: String,
    // Variant fields (depending on `kind`)
    #[serde(default)]
    pub markdown: Option<String>,
    #[serde(default)]
    pub media_rel_path: Option<String>,
    #[serde(default)]
    pub poster_rel_path: Option<String>,
    #[serde(default)]
    pub caption: Option<String>,
    #[serde(default)]
    pub alt_text: Option<String>,
    #[serde(default)]
    pub frame_rel_path: Option<String>,
    #[serde(default)]
    pub inline_html: Option<String>,
    #[serde(default)]
    pub height_px: Option<i64>,
    #[serde(default)]
    pub summary: Option<String>,
    #[serde(default)]
    pub link_url: Option<String>,
    #[serde(default)]
    pub domain: Option<String>,
    #[serde(default)]
    pub excerpt: Option<String>,
    #[serde(default)]
    pub slides: Option<Vec<SlideItemRow>>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AttachVideoReq {
    pub media_rel_path: String,
    #[serde(default)]
    pub poster_rel_path: Option<String>,
    #[serde(default)]
    pub caption: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LinkCardReq {
    #[serde(default)]
    pub parent_id: Option<String>,
    #[serde(default)]
    pub clear_parent: bool,
    #[serde(default)]
    pub related_ids: Option<Vec<String>>,
    #[serde(default)]
    pub add_related_ids: Option<Vec<String>>,
    #[serde(default)]
    pub question: Option<String>,
    #[serde(default)]
    pub notes: Option<String>,
    #[serde(default)]
    pub sort_order: Option<i64>,
    #[serde(default)]
    pub date_key: Option<String>,
    #[serde(default)]
    pub source_url: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TogglePinReq {
    pub pinned: bool,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize, PartialEq)]
pub struct UiFocusDto {
    pub active: bool,
    pub updated_at_ms: i64,
    pub mode: String,
    pub collection_id: String,
    pub collection_title: String,
    pub card_id: String,
    pub card_kind: String,
    pub card_title: String,
    pub zone: String,
    pub slide_index: i64,
    pub slide_title: String,
    pub start_sec: f64,
    pub selected_text: String,
    pub user_note: String,
}

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct SetUiFocusReq {
    #[serde(default)]
    pub mode: String,
    #[serde(default)]
    pub collection_id: String,
    #[serde(default)]
    pub collection_title: String,
    pub card_id: String,
    #[serde(default)]
    pub card_kind: String,
    #[serde(default)]
    pub card_title: String,
    #[serde(default)]
    pub zone: String,
    #[serde(default = "default_neg_one_i64")]
    pub slide_index: i64,
    #[serde(default)]
    pub slide_title: String,
    #[serde(default = "default_neg_one_f64")]
    pub start_sec: f64,
    #[serde(default)]
    pub selected_text: String,
    #[serde(default)]
    pub user_note: String,
}

fn default_neg_one_i64() -> i64 {
    -1
}

fn default_neg_one_f64() -> f64 {
    -1.0
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CardTreeNodeDto {
    pub id: String,
    pub title: String,
    pub kind: String,
    pub date_key: String,
    pub source_url: String,
    pub question: String,
    pub related_ids: Vec<String>,
    pub sort_order: i64,
    pub children: Vec<CardTreeNodeDto>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RelatedMatchDto {
    pub card: CardDto,
    pub collection_title: String,
    pub collection_kind: String,
    pub relation: String,
    pub shared_tags: Vec<String>,
    pub score: i64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CardAssociationsDto {
    pub target_id: String,
    pub target_title: String,
    pub collection_id: String,
    pub date_key: String,
    pub explicit_links: Vec<RelatedMatchDto>,
    pub children: Vec<CardDto>,
    pub tag_resonances: Vec<RelatedMatchDto>,
}
