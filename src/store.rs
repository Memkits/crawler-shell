use std::collections::HashMap;
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::process::Command;
use std::sync::Arc;
use std::sync::atomic::{AtomicI64, AtomicU64, Ordering};
use std::time::{SystemTime, UNIX_EPOCH};

use tokio::sync::broadcast;
use unionid::Engine;
use unionid::migration::MigrationFile;
use unionid::protocol::Request as ProtocolRequest;
use unionid::server::ConcurrentEngine;

use crate::model::{
    AttachVideoReq, CardAssociationsDto, CardDto, CardPayload, CardRow, CardTreeNodeDto,
    CollectionDto, CollectionRow, CollectionStatus, CreateCardReq, CreateCollectionReq, HealthDto,
    LinkCardReq, RelatedMatchDto, RevisionDto, SetUiFocusReq, SlideInputItem, SlideItemRow,
    StatsDto, UiFocusDto, WorkspaceSnapshotDto, normalize_collection_kind,
};

const MIGRATION_0001: &str = include_str!("../db/migrations/0001_initial.unid");
const MIGRATION_0002: &str = include_str!("../db/migrations/0002_knowledge_tree.unid");
const MIGRATION_0003: &str = include_str!("../db/migrations/0003_slides_and_video.unid");
const MIGRATION_0004: &str = include_str!("../db/migrations/0004_news_channels.unid");

static ID_SEQ: AtomicU64 = AtomicU64::new(1);

pub fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|d| d.as_millis() as i64)
        .unwrap_or(0)
}

pub fn generate_id(prefix: &str) -> String {
    let ts = now_ms();
    let seq = ID_SEQ.fetch_add(1, Ordering::Relaxed) & 0xffff;
    let pid = std::process::id() & 0xffff;
    format!("{prefix}-{ts:x}-{pid:04x}{seq:04x}")
}

pub fn sanitize_slug(raw: &str) -> String {
    let mut out = String::with_capacity(raw.len());
    let mut prev_dash = false;
    for ch in raw.chars() {
        if ch.is_ascii_alphanumeric() {
            out.push(ch.to_ascii_lowercase());
            prev_dash = false;
        } else if (ch == '-' || ch == '_' || ch == '.' || ch.is_whitespace())
            && !prev_dash
            && !out.is_empty()
        {
            if ch == '.' {
                out.push('.');
            } else {
                out.push('-');
            }
            prev_dash = true;
        }
    }
    let trimmed = out.trim_matches(|c| c == '-' || c == '.');
    if trimmed.is_empty() {
        "asset".to_owned()
    } else {
        trimmed.to_owned()
    }
}

pub fn ensure_safe_rel_path(rel: &str) -> Result<PathBuf, String> {
    let trimmed = rel.trim().trim_start_matches('/');
    if trimmed.is_empty() {
        return Err("relative asset path cannot be empty".into());
    }
    let path = Path::new(trimmed);
    let mut clean = PathBuf::new();
    for comp in path.components() {
        match comp {
            Component::Normal(seg) => clean.push(seg),
            _ => {
                return Err(format!(
                    "unsafe relative path '{rel}': parent or root components are forbidden"
                ));
            }
        }
    }
    Ok(clean)
}

#[derive(Debug, Clone)]
pub struct DataLayout {
    pub root: PathBuf,
    pub db_file: PathBuf,
    pub focus_file: PathBuf,
    pub media_dir: PathBuf,
    pub frames_dir: PathBuf,
}

#[derive(Debug, Clone)]
pub struct IngestedVideo {
    pub video_rel_path: String,
    pub poster_rel_path: Option<String>,
    pub normalized_note: String,
}

pub fn resolve_project_root() -> PathBuf {
    if let Ok(explicit) = std::env::var("CRAWLER_SHELL_ROOT")
        && !explicit.trim().is_empty()
    {
        return PathBuf::from(explicit);
    }
    if let Ok(exe) = std::env::current_exe()
        && let Some( maybe_root ) = exe.parent().and_then(|p| p.parent()).and_then(|p| p.parent())
        && maybe_root.join("Cargo.toml").is_file()
    {
        return maybe_root.to_path_buf();
    }
    std::env::current_dir().unwrap_or_else(|_| PathBuf::from("."))
}

impl DataLayout {
    pub fn resolve(explicit: Option<&Path>) -> Result<Self, String> {
        let base = if let Some(p) = explicit {
            p.to_path_buf()
        } else if let Ok(env_dir) = std::env::var("CRAWLER_SHELL_DATA_DIR")
            && !env_dir.trim().is_empty()
        {
            PathBuf::from(env_dir)
        } else {
            resolve_project_root().join(".local-data")
        };

        fs::create_dir_all(&base)
            .map_err(|e| format!("failed to create data directory {}: {e}", base.display()))?;
        let root = base.canonicalize().unwrap_or_else(|_| base.clone());
        let db_dir = root.join("db");
        let media_dir = root.join("media");
        let frames_dir = root.join("frames");
        for dir in [&db_dir, &media_dir, &frames_dir] {
            fs::create_dir_all(dir)
                .map_err(|e| format!("failed to create directory {}: {e}", dir.display()))?;
        }
        let db_file = db_dir.join("crawler.redb");
        let focus_file = root.join("focus.json");
        Ok(Self {
            root,
            db_file,
            focus_file,
            media_dir,
            frames_dir,
        })
    }

    pub fn read_focus(&self) -> Result<UiFocusDto, String> {
        if !self.focus_file.is_file() {
            return Ok(UiFocusDto::default());
        }
        let raw = fs::read_to_string(&self.focus_file)
            .map_err(|e| format!("failed reading {}: {e}", self.focus_file.display()))?;
        serde_json::from_str::<UiFocusDto>(&raw)
            .map_err(|e| format!("invalid focus.json: {e}"))
    }

    pub fn write_focus(&self, req: SetUiFocusReq) -> Result<UiFocusDto, String> {
        let dto = UiFocusDto {
            active: !req.card_id.trim().is_empty(),
            updated_at_ms: now_ms(),
            mode: if req.mode.trim().is_empty() {
                "button".into()
            } else {
                req.mode.trim().to_owned()
            },
            collection_id: req.collection_id.trim().to_owned(),
            collection_title: req.collection_title.trim().to_owned(),
            card_id: req.card_id.trim().to_owned(),
            card_kind: req.card_kind.trim().to_owned(),
            card_title: req.card_title.trim().to_owned(),
            zone: if req.zone.trim().is_empty() {
                "card".into()
            } else {
                req.zone.trim().to_owned()
            },
            slide_index: req.slide_index,
            slide_title: req.slide_title.trim().to_owned(),
            start_sec: req.start_sec,
            selected_text: req.selected_text.trim().to_owned(),
            user_note: req.user_note.trim().to_owned(),
        };
        let serialized = serde_json::to_string_pretty(&dto)
            .map_err(|e| format!("failed serializing focus: {e}"))?;
        fs::write(&self.focus_file, serialized)
            .map_err(|e| format!("failed writing {}: {e}", self.focus_file.display()))?;
        Ok(dto)
    }

    pub fn clear_focus(&self) -> Result<UiFocusDto, String> {
        if self.focus_file.is_file() {
            let _ = fs::remove_file(&self.focus_file);
        }
        Ok(UiFocusDto::default())
    }

    pub fn ingest_media_file(&self, src_file: &Path, prefix_id: &str) -> Result<String, String> {
        if !src_file.is_file() {
            return Err(format!(
                "source media file does not exist: {}",
                src_file.display()
            ));
        }
        let orig_name = src_file
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or("media.bin");
        let safe_name = sanitize_slug(orig_name);
        let target_name = format!("{prefix_id}-{safe_name}");
        let dest = self.media_dir.join(&target_name);
        fs::copy(src_file, &dest).map_err(|e| {
            format!(
                "failed to copy media {} -> {}: {e}",
                src_file.display(),
                dest.display()
            )
        })?;
        Ok(target_name)
    }

    /// Ingests a video file into `.local-data/media/` with browser playback normalization:
    /// - Keeps native `.webm` (VP8/VP9/AV1) as-is.
    /// - Remuxes already-compatible H.264 `yuv420p` `.mp4` with `-movflags +faststart` for instant HTTP 206 Range seeking.
    /// - Transcodes non-browser-safe containers/pixel-formats (`.mkv`, `.mov`, `.avi`, HEVC, RGB/YUV444 H.264) to universal H.264 `yuv420p` `.mp4` when `ffmpeg` is available.
    /// - Auto-extracts a PNG poster frame if `explicit_poster` is `None` and `ffmpeg` is available.
    pub fn ingest_video_file(
        &self,
        src_file: &Path,
        explicit_poster: Option<&Path>,
        prefix_id: &str,
    ) -> Result<IngestedVideo, String> {
        if !src_file.is_file() {
            return Err(format!(
                "source video file does not exist: {}",
                src_file.display()
            ));
        }
        let ext = src_file
            .extension()
            .and_then(|s| s.to_str())
            .unwrap_or("")
            .to_ascii_lowercase();
        let stem = src_file
            .file_stem()
            .and_then(|s| s.to_str())
            .map(sanitize_slug)
            .unwrap_or_else(|| "video".into());

        let has_ffmpeg = Command::new(ffmpeg_bin()).arg("-version").output().is_ok();
        let probe_info = probe_video_stream(src_file);

        let (video_rel_path, normalized_note) = if ext == "webm" {
            let target_name = format!("{prefix_id}-{stem}.webm");
            let dest = self.media_dir.join(&target_name);
            fs::copy(src_file, &dest)
                .map_err(|e| format!("failed copying WebM video: {e}"))?;
            (target_name, "native-webm".to_owned())
        } else if has_ffmpeg {
            let target_name = format!("{prefix_id}-{stem}.mp4");
            let dest = self.media_dir.join(&target_name);
            let is_compatible_mp4 = (ext == "mp4" || ext == "m4v")
                && matches!(
                    probe_info.as_ref(),
                    Some((codec, pix)) if codec == "h264" && pix == "yuv420p"
                );

            if is_compatible_mp4 {
                let status = Command::new(ffmpeg_bin())
                    .args(["-y", "-v", "error", "-i"])
                    .arg(src_file)
                    .args(["-c", "copy", "-movflags", "+faststart"])
                    .arg(&dest)
                    .status();
                match status {
                    Ok(s) if s.success() => (target_name, "mp4-faststart-remux".to_owned()),
                    _ => {
                        fs::copy(src_file, &dest)
                            .map_err(|e| format!("failed copying MP4 video: {e}"))?;
                        (target_name, "mp4-direct-copy".to_owned())
                    }
                }
            } else {
                let status = Command::new(ffmpeg_bin())
                    .args(["-y", "-v", "error", "-i"])
                    .arg(src_file)
                    .args([
                        "-c:v",
                        "libx264",
                        "-preset",
                        "veryfast",
                        "-crf",
                        "22",
                        "-pix_fmt",
                        "yuv420p",
                        "-vf",
                        "scale=trunc(iw/2)*2:trunc(ih/2)*2",
                        "-c:a",
                        "aac",
                        "-b:a",
                        "128k",
                        "-movflags",
                        "+faststart",
                    ])
                    .arg(&dest)
                    .status()
                    .map_err(|e| format!("failed launching ffmpeg: {e}"))?;
                if status.success() {
                    (target_name, "transcoded-h264-yuv420p-faststart".to_owned())
                } else {
                    let fallback = self.ingest_media_file(src_file, prefix_id)?;
                    (fallback, "raw-fallback-copy".to_owned())
                }
            }
        } else {
            let rel = self.ingest_media_file(src_file, prefix_id)?;
            (rel, "direct-copy-no-ffmpeg".to_owned())
        };

        let poster_rel_path = if let Some(p) = explicit_poster {
            Some(self.ingest_media_file(p, &format!("{prefix_id}-poster"))?)
        } else if has_ffmpeg {
            let auto_poster_name = format!("{prefix_id}-auto-poster.png");
            let auto_poster_dest = self.media_dir.join(&auto_poster_name);
            let stored_video_path = self.media_dir.join(&video_rel_path);
            let ok_half_sec = Command::new(ffmpeg_bin())
                .args(["-y", "-v", "error", "-ss", "0.5", "-i"])
                .arg(&stored_video_path)
                .args(["-frames:v", "1", "-update", "1"])
                .arg(&auto_poster_dest)
                .status()
                .map(|s| s.success() && auto_poster_dest.is_file())
                .unwrap_or(false);
            if ok_half_sec {
                Some(auto_poster_name)
            } else {
                let ok_zero = Command::new(ffmpeg_bin())
                    .args(["-y", "-v", "error", "-ss", "0", "-i"])
                    .arg(&stored_video_path)
                    .args(["-frames:v", "1", "-update", "1"])
                    .arg(&auto_poster_dest)
                    .status()
                    .map(|s| s.success() && auto_poster_dest.is_file())
                    .unwrap_or(false);
                if ok_zero {
                    Some(auto_poster_name)
                } else {
                    None
                }
            }
        } else {
            None
        };

        Ok(IngestedVideo {
            video_rel_path,
            poster_rel_path,
            normalized_note,
        })
    }

    /// Links (zero-copy Unix symlink) an already-rendered 1080p H.264 `.mp4` into `.local-data/media/`
    /// or physically copies/normalizes it when `copy_video` is true.
    pub fn link_or_ingest_lecture_video(
        &self,
        src_file: &Path,
        explicit_poster: Option<&Path>,
        prefix_id: &str,
        copy_video: bool,
    ) -> Result<IngestedVideo, String> {
        if copy_video {
            return self.ingest_video_file(src_file, explicit_poster, prefix_id);
        }
        if !src_file.is_file() {
            return Err(format!(
                "lecture video file does not exist: {}",
                src_file.display()
            ));
        }
        let canonical_src = src_file
            .canonicalize()
            .map_err(|e| format!("failed resolving {}: {e}", src_file.display()))?;
        let ext = canonical_src
            .extension()
            .and_then(|s| s.to_str())
            .unwrap_or("mp4")
            .to_ascii_lowercase();
        let target_name = format!("{prefix_id}-lecture.{ext}");
        let dest = self.media_dir.join(&target_name);
        if fs::symlink_metadata(&dest).is_ok() {
            let _ = fs::remove_file(&dest);
        }
        #[cfg(unix)]
        {
            std::os::unix::fs::symlink(&canonical_src, &dest).map_err(|e| {
                format!(
                    "failed symlinking {} -> {}: {e}",
                    canonical_src.display(),
                    dest.display()
                )
            })?;
        }
        #[cfg(not(unix))]
        {
            fs::copy(&canonical_src, &dest).map_err(|e| {
                format!(
                    "failed copying {} -> {}: {e}",
                    canonical_src.display(),
                    dest.display()
                )
            })?;
        }

        let poster_rel_path = if let Some(p) = explicit_poster {
            Some(self.ingest_media_file(p, &format!("{prefix_id}-poster"))?)
        } else if Command::new(ffmpeg_bin()).arg("-version").output().is_ok() {
            let auto_poster_name = format!("{prefix_id}-auto-poster.jpg");
            let auto_poster_dest = self.media_dir.join(&auto_poster_name);
            if !auto_poster_dest.is_file() {
                let _ = Command::new(ffmpeg_bin())
                    .args(["-nostdin", "-y", "-v", "error", "-ss", "1.0", "-i"])
                    .arg(&canonical_src)
                    .args(["-vf", "scale=1280:-2", "-frames:v", "1", "-q:v", "3"])
                    .arg(&auto_poster_dest)
                    .status();
            }
            auto_poster_dest.is_file().then_some(auto_poster_name)
        } else {
            None
        };

        Ok(IngestedVideo {
            video_rel_path: target_name,
            poster_rel_path,
            normalized_note: "zero-copy-symlink".to_owned(),
        })
    }

    pub fn materialize_slide_inputs(
        &self,
        deck_prefix: &str,
        inputs: Vec<SlideInputItem>,
    ) -> Result<Vec<SlideItemRow>, String> {
        if inputs.is_empty() {
            return Err("slide deck must contain at least 1 slide".into());
        }
        let mut out = Vec::with_capacity(inputs.len());
        for (idx, item) in inputs.into_iter().enumerate() {
            let title = item.title.trim().to_owned();
            if title.is_empty() {
                return Err(format!("slide #{} title cannot be empty", idx + 1));
            }
            let image_rel_path = if let Some(local_file) = item.image_file.as_deref()
                && !local_file.trim().is_empty()
            {
                let rel = self.ingest_media_file(
                    Path::new(local_file.trim()),
                    &format!("{deck_prefix}-s{:02}", idx + 1),
                )?;
                Some(rel)
            } else if let Some(rel) = item.image_rel_path.as_deref()
                && !rel.trim().is_empty()
            {
                Some(
                    ensure_safe_rel_path(rel)?
                        .to_string_lossy()
                        .replace('\\', "/"),
                )
            } else {
                None
            };
            out.push(SlideItemRow {
                title,
                subtitle: item.subtitle.trim().to_owned(),
                bullets: item
                    .bullets
                    .into_iter()
                    .map(|b| b.trim().to_owned())
                    .filter(|b| !b.is_empty())
                    .collect(),
                callout: item.callout.trim().to_owned(),
                narration: item.narration.trim().to_owned(),
                image_rel_path,
                start_sec: item.start_sec,
            });
        }
        Ok(out)
    }

    pub fn ingest_inline_html(&self, frame_slug: &str, html: &str) -> Result<String, String> {
        let slug = sanitize_slug(frame_slug);
        let dir = self.frames_dir.join(&slug);
        fs::create_dir_all(&dir)
            .map_err(|e| format!("failed to create frame dir {}: {e}", dir.display()))?;
        let index_path = dir.join("index.html");
        fs::write(&index_path, html)
            .map_err(|e| format!("failed to write {}: {e}", index_path.display()))?;
        Ok(format!("{slug}/index.html"))
    }

    pub fn ingest_html_file(&self, frame_slug: &str, html_file: &Path) -> Result<String, String> {
        if !html_file.is_file() {
            return Err(format!("HTML file does not exist: {}", html_file.display()));
        }
        let slug = sanitize_slug(frame_slug);
        let dir = self.frames_dir.join(&slug);
        fs::create_dir_all(&dir)
            .map_err(|e| format!("failed to create frame dir {}: {e}", dir.display()))?;
        let index_path = dir.join("index.html");
        fs::copy(html_file, &index_path)
            .map_err(|e| format!("failed to copy HTML file to {}: {e}", index_path.display()))?;
        Ok(format!("{slug}/index.html"))
    }

    pub fn ingest_frame_dir(
        &self,
        frame_slug: &str,
        src_dir: &Path,
        entry_file: &str,
    ) -> Result<String, String> {
        if !src_dir.is_dir() {
            return Err(format!(
                "frame directory does not exist: {}",
                src_dir.display()
            ));
        }
        let entry_rel = ensure_safe_rel_path(entry_file)?;
        if !src_dir.join(&entry_rel).is_file() {
            return Err(format!(
                "entry HTML '{}' not found inside {}",
                entry_rel.display(),
                src_dir.display()
            ));
        }
        let slug = sanitize_slug(frame_slug);
        let dest_dir = self.frames_dir.join(&slug);
        copy_dir_recursive(src_dir, &dest_dir)?;
        let rel_str = entry_rel.to_string_lossy().replace('\\', "/");
        Ok(format!("{slug}/{rel_str}"))
    }
}

fn copy_dir_recursive(src: &Path, dst: &Path) -> Result<(), String> {
    fs::create_dir_all(dst)
        .map_err(|e| format!("failed to create directory {}: {e}", dst.display()))?;
    let entries =
        fs::read_dir(src).map_err(|e| format!("failed to read directory {}: {e}", src.display()))?;
    for entry in entries {
        let entry = entry.map_err(|e| format!("failed reading directory entry: {e}"))?;
        let file_type = entry
            .file_type()
            .map_err(|e| format!("failed reading file type: {e}"))?;
        let name = entry.file_name();
        let name_str = name.to_string_lossy();
        if name_str == ".git" || name_str == "node_modules" || name_str == ".DS_Store" {
            continue;
        }
        let src_path = entry.path();
        let dst_path = dst.join(&name);
        if file_type.is_dir() {
            copy_dir_recursive(&src_path, &dst_path)?;
        } else if file_type.is_file() {
            fs::copy(&src_path, &dst_path).map_err(|e| {
                format!(
                    "failed to copy {} -> {}: {e}",
                    src_path.display(),
                    dst_path.display()
                )
            })?;
        }
    }
    Ok(())
}

#[derive(Clone)]
pub struct Store {
    pub layout: DataLayout,
    pub engine: ConcurrentEngine,
    revision: Arc<AtomicI64>,
    events_tx: broadcast::Sender<i64>,
}

impl Store {
    pub fn open(layout: DataLayout) -> Result<Self, String> {
        let mut raw_engine = Engine::open_redb(&layout.db_file).map_err(|e| {
            format!(
                "failed to open UnionID database at {}: {} ({})",
                layout.db_file.display(),
                e.message,
                e.code
            )
        })?;
        let mig1 = MigrationFile::parse(MIGRATION_0001)
            .map_err(|e| format!("invalid migration 0001: {} ({})", e.message, e.code))?;
        let mig2 = MigrationFile::parse(MIGRATION_0002)
            .map_err(|e| format!("invalid migration 0002: {} ({})", e.message, e.code))?;
        let mig3 = MigrationFile::parse(MIGRATION_0003)
            .map_err(|e| format!("invalid migration 0003: {} ({})", e.message, e.code))?;
        let mig4 = MigrationFile::parse(MIGRATION_0004)
            .map_err(|e| format!("invalid migration 0004: {} ({})", e.message, e.code))?;
        raw_engine
            .apply_migrations(&[mig1, mig2, mig3, mig4])
            .map_err(|e| format!("failed applying UnionID migrations: {} ({})", e.message, e.code))?;

        let initial_rev = now_ms();
        let (events_tx, _) = broadcast::channel(64);
        Ok(Self {
            layout,
            engine: ConcurrentEngine::new(raw_engine),
            revision: Arc::new(AtomicI64::new(initial_rev)),
            events_tx,
        })
    }

    pub fn current_revision(&self) -> i64 {
        let mem = self.revision.load(Ordering::SeqCst);
        let disk_mtime = fs::metadata(&self.layout.db_file)
            .and_then(|m| m.modified())
            .ok()
            .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
            .map(|d| d.as_millis() as i64)
            .unwrap_or(0);
        mem.max(disk_mtime)
    }

    pub fn revision_dto(&self) -> RevisionDto {
        RevisionDto {
            revision: self.current_revision(),
        }
    }

    pub fn subscribe_events(&self) -> broadcast::Receiver<i64> {
        self.events_tx.subscribe()
    }

    pub fn bump_revision(&self) -> i64 {
        let next = self.current_revision() + 1;
        self.revision.store(next, Ordering::SeqCst);
        let _ = self.events_tx.send(next);
        next
    }

    pub fn health(&self) -> Result<HealthDto, String> {
        let req = ProtocolRequest::query(generate_id("health"), "from collections | take 1");
        let resp = self.engine.execute_protocol_request(req);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        let (schema_revision, schema_hash) = resp
            .schema
            .map(|s| (s.revision, s.hash))
            .unwrap_or_else(|| (0, String::new()));
        Ok(HealthDto {
            ok: true,
            service: "crawler-shell".into(),
            database: "unionid/redb".into(),
            schema_revision,
            schema_hash,
            data_dir: self.layout.root.display().to_string(),
        })
    }

    fn query_all_collection_rows(&self) -> Result<Vec<CollectionRow>, String> {
        let req = ProtocolRequest::query(
            generate_id("q-cols"),
            "from collections\nsort {-updated_at_ms, id}",
        );
        let resp = self.engine.execute_protocol_request(req);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        let mut rows = resp
            .typed_rows::<CollectionRow>()
            .map_err(|e| format!("failed decoding CollectionRow: {} ({})", e.message, e.code))?;
        rows.sort_by(|a, b| {
            let rank = |s: &CollectionStatus| match s {
                CollectionStatus::Pinned => 0,
                CollectionStatus::Active => 1,
                CollectionStatus::Archived => 2,
            };
            rank(&a.status)
                .cmp(&rank(&b.status))
                .then_with(|| b.updated_at_ms.cmp(&a.updated_at_ms))
                .then_with(|| a.id.cmp(&b.id))
        });
        Ok(rows)
    }

    fn query_all_card_rows(&self) -> Result<Vec<CardRow>, String> {
        let req = ProtocolRequest::query(
            generate_id("q-cards"),
            "from cards\nsort {sort_order, -created_at_ms, id}",
        );
        let resp = self.engine.execute_protocol_request(req);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        let mut rows = resp
            .typed_rows::<CardRow>()
            .map_err(|e| format!("failed decoding CardRow: {} ({})", e.message, e.code))?;
        rows.sort_by(|a, b| {
            b.pinned
                .cmp(&a.pinned)
                .then_with(|| a.sort_order.cmp(&b.sort_order))
                .then_with(|| a.created_at_ms.cmp(&b.created_at_ms))
                .then_with(|| a.id.cmp(&b.id))
        });
        Ok(rows)
    }

    pub fn workspace_snapshot(&self) -> Result<WorkspaceSnapshotDto, String> {
        let col_rows = self.query_all_collection_rows()?;
        let card_rows = self.query_all_card_rows()?;

        let news_col_ids: std::collections::HashSet<String> = col_rows
            .iter()
            .filter(|c| normalize_collection_kind(&c.kind) == "news")
            .map(|c| c.id.clone())
            .collect();
        let news_channels = news_col_ids.len() as i64;
        let news_digest_root_ids: std::collections::HashSet<String> = card_rows
            .iter()
            .filter(|c| {
                news_col_ids.contains(&c.collection_id)
                    && c.parent_id.as_deref().is_none_or(|p| p.trim().is_empty())
            })
            .map(|c| c.id.clone())
            .collect();

        let mut col_counts: HashMap<String, i64> = HashMap::new();
        let mut col_roots: HashMap<String, i64> = HashMap::new();
        let mut child_counts: HashMap<String, i64> = HashMap::new();
        let mut root_cards = 0;
        let mut news_items = 0;
        let mut note_cards = 0;
        let mut image_cards = 0;
        let mut video_cards = 0;
        let mut frame_cards = 0;
        let mut link_cards = 0;
        let mut deck_cards = 0;

        for card in &card_rows {
            *col_counts.entry(card.collection_id.clone()).or_insert(0) += 1;
            match card.parent_id.as_deref() {
                Some(pid) if !pid.trim().is_empty() => {
                    *child_counts.entry(pid.to_owned()).or_insert(0) += 1;
                    if news_digest_root_ids.contains(pid) {
                        news_items += 1;
                    }
                }
                _ => {
                    root_cards += 1;
                    *col_roots.entry(card.collection_id.clone()).or_insert(0) += 1;
                }
            }
            match &card.payload {
                CardPayload::Note { .. } => note_cards += 1,
                CardPayload::Image { .. } => image_cards += 1,
                CardPayload::Video { .. } => video_cards += 1,
                CardPayload::HtmlFrame { .. } => frame_cards += 1,
                CardPayload::Link { .. } => link_cards += 1,
                CardPayload::Deck { .. } => deck_cards += 1,
            }
        }

        let collections: Vec<CollectionDto> = col_rows
            .into_iter()
            .map(|row| {
                let c = col_counts.get(&row.id).copied().unwrap_or(0);
                let r = col_roots.get(&row.id).copied().unwrap_or(0);
                CollectionDto::from_row(row, c, r)
            })
            .collect();
        let cards: Vec<CardDto> = card_rows
            .into_iter()
            .map(|row| {
                let cc = child_counts.get(&row.id).copied().unwrap_or(0);
                CardDto::from_row(row, cc)
            })
            .collect();

        let stats = StatsDto {
            total_collections: collections.len() as i64,
            news_channels,
            total_cards: cards.len() as i64,
            news_items,
            root_cards,
            note_cards,
            image_cards,
            video_cards,
            frame_cards,
            link_cards,
            deck_cards,
        };

        Ok(WorkspaceSnapshotDto {
            revision: self.current_revision(),
            collections,
            cards,
            stats,
            data_dir: self.layout.root.display().to_string(),
        })
    }

    pub fn list_collections(&self) -> Result<Vec<CollectionDto>, String> {
        Ok(self.workspace_snapshot()?.collections)
    }

    pub fn create_collection(&self, req: CreateCollectionReq) -> Result<CollectionDto, String> {
        let title = req.title.trim();
        if title.is_empty() {
            return Err("collection title cannot be empty".into());
        }
        let status = match req.status.as_deref() {
            Some(s) => CollectionStatus::from_wire(s)?,
            None => CollectionStatus::Active,
        };
        let id = req
            .id
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(sanitize_slug)
            .unwrap_or_else(|| generate_id("col"));
        let ts = now_ms();
        let existing_col = self
            .query_all_collection_rows()
            .ok()
            .and_then(|rows| rows.into_iter().find(|c| c.id == id));
        let existing_created = existing_col.as_ref().map(|c| c.created_at_ms).unwrap_or(ts);
        let resolved_kind = match req.kind.as_deref() {
            Some(k) if !k.trim().is_empty() => normalize_collection_kind(k),
            _ => existing_col
                .as_ref()
                .map(|c| normalize_collection_kind(&c.kind))
                .unwrap_or_else(|| "topic".into()),
        };
        let tags = normalize_list(req.tags);
        let row = CollectionRow {
            id: id.clone(),
            title: title.to_owned(),
            summary: req.summary.trim().to_owned(),
            topic: if req.topic.trim().is_empty() {
                "general".into()
            } else {
                req.topic.trim().to_owned()
            },
            tags,
            status,
            created_at_ms: existing_created,
            updated_at_ms: ts,
            kind: resolved_kind,
        };

        let query = ProtocolRequest::query(
            generate_id("upsert-col"),
            "upsert collections $row\nreturning",
        )
        .with_serde_param("row", &row)
        .map_err(|e| format!("failed binding CollectionRow: {} ({})", e.message, e.code))?;

        let resp = self.engine.execute_protocol_request(query);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        let snap = self.workspace_snapshot()?;
        Ok(snap
            .collections
            .into_iter()
            .find(|c| c.id == id)
            .unwrap_or_else(|| CollectionDto::from_row(row, 0, 0)))
    }

    pub fn update_collection_status(
        &self,
        collection_id: &str,
        status_str: &str,
    ) -> Result<CollectionDto, String> {
        let new_status = CollectionStatus::from_wire(status_str)?;
        let cols = self.query_all_collection_rows()?;
        let mut target = cols
            .into_iter()
            .find(|c| c.id == collection_id)
            .ok_or_else(|| format!("collection '{collection_id}' not found"))?;
        target.status = new_status;
        target.updated_at_ms = now_ms();

        let query = ProtocolRequest::query(
            generate_id("upd-col"),
            "upsert collections $row\nreturning",
        )
        .with_serde_param("row", &target)
        .map_err(|e| format!("failed binding CollectionRow: {} ({})", e.message, e.code))?;
        let resp = self.engine.execute_protocol_request(query);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        let snap = self.workspace_snapshot()?;
        Ok(snap
            .collections
            .into_iter()
            .find(|c| c.id == collection_id)
            .unwrap_or_else(|| CollectionDto::from_row(target, 0, 0)))
    }

    pub fn delete_collection(&self, collection_id: &str) -> Result<(), String> {
        let del_cards = ProtocolRequest::query(
            generate_id("del-col-cards"),
            "delete cards\nfilter collection_id == $cid",
        )
        .with_serde_param("cid", &collection_id.to_owned())
        .map_err(|e| format!("param error: {}", e.message))?;
        let r1 = self.engine.execute_protocol_request(del_cards);
        if let Some(err) = r1.error {
            return Err(format!("{}: {}", err.code, err.message));
        }

        let del_col = ProtocolRequest::query(
            generate_id("del-col"),
            "delete collections\nfilter id == $cid",
        )
        .with_serde_param("cid", &collection_id.to_owned())
        .map_err(|e| format!("param error: {}", e.message))?;
        let r2 = self.engine.execute_protocol_request(del_col);
        if let Some(err) = r2.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        Ok(())
    }

    pub fn list_cards(
        &self,
        collection_id: Option<&str>,
        kind: Option<&str>,
        parent_id: Option<&str>,
    ) -> Result<Vec<CardDto>, String> {
        let mut cards = self.workspace_snapshot()?.cards;
        if let Some(cid) = collection_id
            && !cid.trim().is_empty()
            && cid != "all"
        {
            cards.retain(|c| c.collection_id == cid);
        }
        if let Some(k) = kind
            && !k.trim().is_empty()
            && k != "all"
        {
            cards.retain(|c| c.kind.eq_ignore_ascii_case(k));
        }
        if let Some(pid) = parent_id {
            if pid == "root" {
                cards.retain(|c| c.parent_id.is_empty());
            } else if !pid.trim().is_empty() {
                cards.retain(|c| c.parent_id == pid);
            }
        }
        Ok(cards)
    }

    pub fn card_tree(&self, collection_id: Option<&str>) -> Result<Vec<CardTreeNodeDto>, String> {
        let cards = self.list_cards(collection_id, None, None)?;
        let by_id: HashMap<&str, &CardDto> = cards.iter().map(|c| (c.id.as_str(), c)).collect();
        let mut children_map: HashMap<&str, Vec<&CardDto>> = HashMap::new();
        let mut roots: Vec<&CardDto> = Vec::new();

        for c in &cards {
            if !c.parent_id.is_empty() && by_id.contains_key(c.parent_id.as_str()) {
                children_map
                    .entry(c.parent_id.as_str())
                    .or_default()
                    .push(c);
            } else {
                roots.push(c);
            }
        }

        fn build_node(
            card: &CardDto,
            children_map: &HashMap<&str, Vec<&CardDto>>,
            depth: usize,
        ) -> CardTreeNodeDto {
            let children = if depth > 16 {
                Vec::new()
            } else {
                children_map
                    .get(card.id.as_str())
                    .map(|kids| {
                        kids.iter()
                            .map(|k| build_node(k, children_map, depth + 1))
                            .collect()
                    })
                    .unwrap_or_default()
            };
            CardTreeNodeDto {
                id: card.id.clone(),
                title: card.title.clone(),
                kind: card.kind.clone(),
                date_key: card.date_key.clone(),
                source_url: card.source_url.clone(),
                question: card.question.clone(),
                related_ids: card.related_ids.clone(),
                sort_order: card.sort_order,
                children,
            }
        }

        Ok(roots
            .into_iter()
            .map(|r| build_node(r, &children_map, 0))
            .collect())
    }

    pub fn get_card(&self, card_id: &str) -> Result<CardDto, String> {
        self.workspace_snapshot()?
            .cards
            .into_iter()
            .find(|c| c.id == card_id)
            .ok_or_else(|| format!("card '{card_id}' not found"))
    }

    pub fn create_card(&self, req: CreateCardReq) -> Result<CardDto, String> {
        let title = req.title.trim();
        if title.is_empty() {
            return Err("card title cannot be empty".into());
        }
        let collection_id = req.collection_id.trim();
        if collection_id.is_empty() {
            return Err("collection_id cannot be empty".into());
        }
        let mut target_col = self
            .query_all_collection_rows()?
            .into_iter()
            .find(|c| c.id == collection_id)
            .ok_or_else(|| {
                format!(
                    "collection '{collection_id}' does not exist; create it first with `collection create`"
                )
            })?;

        let card_id = req
            .id
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty())
            .map(sanitize_slug)
            .unwrap_or_else(|| generate_id("card"));

        let all_existing = self.query_all_card_rows()?;
        let existing_card = all_existing.iter().find(|c| c.id == card_id);

        let parent_id = req
            .parent_id
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty() && *s != "root" && *s != card_id)
            .map(str::to_owned);

        let payload = match req.kind.trim().to_ascii_lowercase().as_str() {
            "note" => CardPayload::Note {
                markdown: req.markdown.clone().unwrap_or_default(),
            },
            "image" => {
                let rel = req
                    .media_rel_path
                    .as_deref()
                    .ok_or_else(|| "image card requires media_rel_path".to_owned())?;
                let clean = ensure_safe_rel_path(rel)?;
                CardPayload::Image {
                    media_rel_path: clean.to_string_lossy().replace('\\', "/"),
                    caption: req.caption.unwrap_or_default(),
                    alt_text: req.alt_text.unwrap_or_else(|| title.to_owned()),
                }
            }
            "video" => {
                let rel = req
                    .media_rel_path
                    .as_deref()
                    .ok_or_else(|| "video card requires media_rel_path".to_owned())?;
                let clean = ensure_safe_rel_path(rel)?;
                let poster_clean = match req.poster_rel_path.as_deref() {
                    Some(p) if !p.trim().is_empty() => {
                        Some(ensure_safe_rel_path(p)?.to_string_lossy().replace('\\', "/"))
                    }
                    _ => None,
                };
                CardPayload::Video {
                    media_rel_path: clean.to_string_lossy().replace('\\', "/"),
                    poster_rel_path: poster_clean,
                    caption: req.caption.unwrap_or_default(),
                }
            }
            "frame" | "iframe" | "html" | "canvas" => {
                let frame_rel = if let Some(inline_html) = req.inline_html.as_deref()
                    && !inline_html.trim().is_empty()
                {
                    self.layout.ingest_inline_html(&card_id, inline_html)?
                } else if let Some(rel) = req.frame_rel_path.as_deref() {
                    ensure_safe_rel_path(rel)?
                        .to_string_lossy()
                        .replace('\\', "/")
                } else {
                    return Err("frame card requires either frame_rel_path or inline_html".into());
                };
                CardPayload::HtmlFrame {
                    frame_rel_path: frame_rel,
                    height_px: req.height_px.unwrap_or(440).clamp(160, 1400),
                    summary: req.summary.unwrap_or_default(),
                }
            }
            "link" => {
                let url = req
                    .link_url
                    .as_deref()
                    .map(str::trim)
                    .filter(|s| !s.is_empty())
                    .ok_or_else(|| "link card requires link_url".to_owned())?
                    .to_owned();
                let domain = req
                    .domain
                    .filter(|d| !d.trim().is_empty())
                    .unwrap_or_else(|| extract_domain(&url));
                CardPayload::Link {
                    url,
                    domain,
                    excerpt: req.excerpt.unwrap_or_default(),
                }
            }
            "deck" | "slides" => {
                let slides = req
                    .slides
                    .filter(|s| !s.is_empty())
                    .ok_or_else(|| "deck card requires non-empty slides array".to_owned())?;
                let video_clean = match req.media_rel_path.as_deref() {
                    Some(v) if !v.trim().is_empty() => {
                        Some(ensure_safe_rel_path(v)?.to_string_lossy().replace('\\', "/"))
                    }
                    _ => None,
                };
                let poster_clean = match req.poster_rel_path.as_deref() {
                    Some(p) if !p.trim().is_empty() => {
                        Some(ensure_safe_rel_path(p)?.to_string_lossy().replace('\\', "/"))
                    }
                    _ => None,
                };
                CardPayload::Deck {
                    slides,
                    video_rel_path: video_clean,
                    poster_rel_path: poster_clean,
                }
            }
            other => {
                return Err(format!(
                    "unsupported card kind '{other}' (expected note | deck | image | video | frame | link)"
                ));
            }
        };

        let resolved_date_key = match req.date_key.as_deref().map(str::trim) {
            Some(d) if !d.is_empty() => d.to_owned(),
            _ => existing_card
                .map(|c| c.date_key.trim().to_owned())
                .filter(|d| !d.is_empty())
                .or_else(|| {
                    parent_id.as_deref().and_then(|pid| {
                        all_existing
                            .iter()
                            .find(|c| c.id == pid && !c.date_key.trim().is_empty())
                            .map(|p| p.date_key.trim().to_owned())
                    })
                })
                .unwrap_or_default(),
        };
        let resolved_source_url = match req.source_url.as_deref().map(str::trim) {
            Some(u) if !u.is_empty() => u.to_owned(),
            Some(_) => String::new(),
            None => existing_card
                .map(|c| c.source_url.clone())
                .unwrap_or_default(),
        };

        let ts = now_ms();
        let row = CardRow {
            id: card_id.clone(),
            collection_id: collection_id.to_owned(),
            title: title.to_owned(),
            source_agent: req
                .source_agent
                .filter(|s| !s.trim().is_empty())
                .unwrap_or_else(|| "agent".into()),
            tags: normalize_list(req.tags),
            pinned: req.pinned,
            payload,
            created_at_ms: existing_card.map(|c| c.created_at_ms).unwrap_or(ts),
            updated_at_ms: ts,
            parent_id,
            related_ids: normalize_list(req.related_ids),
            question: req.question.unwrap_or_default().trim().to_owned(),
            notes: req.notes.unwrap_or_default(),
            sort_order: req.sort_order.unwrap_or(0),
            date_key: resolved_date_key,
            source_url: resolved_source_url,
        };

        let insert_req =
            ProtocolRequest::query(generate_id("upsert-card"), "upsert cards $row\nreturning")
                .with_serde_param("row", &row)
                .map_err(|e| format!("failed binding CardRow: {} ({})", e.message, e.code))?;
        let resp = self.engine.execute_protocol_request(insert_req);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }

        target_col.updated_at_ms = ts;
        if let Ok(touch_col) = ProtocolRequest::query(
            generate_id("touch-col"),
            "upsert collections $row\nreturning",
        )
        .with_serde_param("row", &target_col)
        {
            let _ = self.engine.execute_protocol_request(touch_col);
        }

        self.bump_revision();
        self.get_card(&card_id)
    }

    pub fn link_card(&self, card_id: &str, req: LinkCardReq) -> Result<CardDto, String> {
        let mut target = self
            .query_all_card_rows()?
            .into_iter()
            .find(|c| c.id == card_id)
            .ok_or_else(|| format!("card '{card_id}' not found"))?;

        if req.clear_parent {
            target.parent_id = None;
        } else if let Some(pid) = req.parent_id {
            let trimmed = pid.trim();
            if trimmed.is_empty() || trimmed == "root" {
                target.parent_id = None;
            } else if trimmed != card_id {
                target.parent_id = Some(trimmed.to_owned());
            }
        }
        if let Some(rel) = req.related_ids {
            target.related_ids = normalize_list(rel);
        }
        if let Some(add_rel) = req.add_related_ids {
            let mut merged = target.related_ids.clone();
            merged.extend(add_rel);
            merged.retain(|r| r.trim() != card_id);
            target.related_ids = normalize_list(merged);
        }
        if let Some(q) = req.question {
            target.question = q.trim().to_owned();
        }
        if let Some(n) = req.notes {
            target.notes = n;
        }
        if let Some(ord) = req.sort_order {
            target.sort_order = ord;
        }
        if let Some(dk) = req.date_key {
            target.date_key = dk.trim().to_owned();
        }
        if let Some(su) = req.source_url {
            target.source_url = su.trim().to_owned();
        }
        target.updated_at_ms = now_ms();

        let query =
            ProtocolRequest::query(generate_id("link-card"), "upsert cards $row\nreturning")
                .with_serde_param("row", &target)
                .map_err(|e| format!("failed binding CardRow: {} ({})", e.message, e.code))?;
        let resp = self.engine.execute_protocol_request(query);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        self.get_card(card_id)
    }

    pub fn attach_video(&self, card_id: &str, req: AttachVideoReq) -> Result<CardDto, String> {
        let mut target = self
            .query_all_card_rows()?
            .into_iter()
            .find(|c| c.id == card_id)
            .ok_or_else(|| format!("card '{card_id}' not found"))?;

        let clean_video = ensure_safe_rel_path(&req.media_rel_path)?
            .to_string_lossy()
            .replace('\\', "/");
        let clean_poster = match req.poster_rel_path.as_deref() {
            Some(p) if !p.trim().is_empty() => {
                Some(ensure_safe_rel_path(p)?.to_string_lossy().replace('\\', "/"))
            }
            _ => None,
        };

        target.payload = match target.payload {
            CardPayload::Deck {
                slides,
                poster_rel_path: old_poster,
                ..
            } => CardPayload::Deck {
                slides,
                video_rel_path: Some(clean_video),
                poster_rel_path: clean_poster.or(old_poster),
            },
            CardPayload::Video {
                poster_rel_path: old_poster,
                caption: old_cap,
                ..
            } => CardPayload::Video {
                media_rel_path: clean_video,
                poster_rel_path: clean_poster.or(old_poster),
                caption: req.caption.unwrap_or(old_cap),
            },
            other => {
                let kind_name = match other {
                    CardPayload::Note { .. } => "note",
                    CardPayload::Image { .. } => "image",
                    CardPayload::HtmlFrame { .. } => "frame",
                    CardPayload::Link { .. } => "link",
                    _ => "other",
                };
                return Err(format!(
                    "cannot attach video directly onto '{kind_name}' card '{card_id}'; target must be a 'deck' (slides) or 'video' card (or create a child video card with --parent {card_id})"
                ));
            }
        };
        target.updated_at_ms = now_ms();

        let query =
            ProtocolRequest::query(generate_id("attach-vid"), "upsert cards $row\nreturning")
                .with_serde_param("row", &target)
                .map_err(|e| format!("failed binding CardRow: {} ({})", e.message, e.code))?;
        let resp = self.engine.execute_protocol_request(query);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        self.get_card(card_id)
    }

    pub fn set_card_pinned(&self, card_id: &str, pinned: bool) -> Result<CardDto, String> {
        let mut target = self
            .query_all_card_rows()?
            .into_iter()
            .find(|c| c.id == card_id)
            .ok_or_else(|| format!("card '{card_id}' not found"))?;
        target.pinned = pinned;
        target.updated_at_ms = now_ms();

        let query = ProtocolRequest::query(generate_id("pin-card"), "upsert cards $row\nreturning")
            .with_serde_param("row", &target)
            .map_err(|e| format!("failed binding CardRow: {} ({})", e.message, e.code))?;
        let resp = self.engine.execute_protocol_request(query);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        self.get_card(card_id)
    }

    pub fn delete_card(&self, card_id: &str) -> Result<(), String> {
        let del = ProtocolRequest::query(generate_id("del-card"), "delete cards\nfilter id == $id")
            .with_serde_param("id", &card_id.to_owned())
            .map_err(|e| format!("param error: {}", e.message))?;
        let resp = self.engine.execute_protocol_request(del);
        if let Some(err) = resp.error {
            return Err(format!("{}: {}", err.code, err.message));
        }
        self.bump_revision();
        Ok(())
    }

    pub fn card_associations(
        &self,
        card_id: &str,
        limit: usize,
    ) -> Result<CardAssociationsDto, String> {
        let snap = self.workspace_snapshot()?;
        let col_map: HashMap<&str, (&str, &str)> = snap
            .collections
            .iter()
            .map(|c| (c.id.as_str(), (c.title.as_str(), c.kind.as_str())))
            .collect();
        let target = snap
            .cards
            .iter()
            .find(|c| c.id == card_id)
            .cloned()
            .ok_or_else(|| format!("card '{card_id}' not found"))?;

        let children: Vec<CardDto> = snap
            .cards
            .iter()
            .filter(|c| c.parent_id == target.id)
            .cloned()
            .collect();

        let mut explicit_links = Vec::new();
        let mut explicit_ids = std::collections::HashSet::new();

        for other in &snap.cards {
            if other.id == target.id {
                continue;
            }
            let forward = target.related_ids.iter().any(|r| r == &other.id);
            let reverse = other.related_ids.iter().any(|r| r == &target.id);
            if forward || reverse {
                let (ctitle, ckind) = col_map
                    .get(other.collection_id.as_str())
                    .copied()
                    .unwrap_or((other.collection_id.as_str(), "topic"));
                let shared = shared_tags_ci(&target.tags, &other.tags);
                explicit_ids.insert(other.id.clone());
                explicit_links.push(RelatedMatchDto {
                    card: other.clone(),
                    collection_title: ctitle.to_owned(),
                    collection_kind: ckind.to_owned(),
                    relation: if forward && reverse {
                        "bidirectional".into()
                    } else if forward {
                        "outbound".into()
                    } else {
                        "inbound".into()
                    },
                    shared_tags: shared,
                    score: 100,
                });
            }
        }

        let mut tag_resonances = Vec::new();
        for other in &snap.cards {
            if other.id == target.id
                || other.parent_id == target.id
                || other.id == target.parent_id
                || explicit_ids.contains(&other.id)
            {
                continue;
            }
            let shared = shared_tags_ci(&target.tags, &other.tags);
            let mut score = (shared.len() as i64) * 10;
            for tag in &target.tags {
                let tl = tag.to_lowercase();
                if tl.chars().count() >= 2 && other.title.to_lowercase().contains(&tl) {
                    score += 4;
                }
            }
            if score > 0 {
                let (ctitle, ckind) = col_map
                    .get(other.collection_id.as_str())
                    .copied()
                    .unwrap_or((other.collection_id.as_str(), "topic"));
                tag_resonances.push(RelatedMatchDto {
                    card: other.clone(),
                    collection_title: ctitle.to_owned(),
                    collection_kind: ckind.to_owned(),
                    relation: "shared-tags".into(),
                    shared_tags: shared,
                    score,
                });
            }
        }
        tag_resonances.sort_by(|a, b| {
            b.score
                .cmp(&a.score)
                .then_with(|| b.card.updated_at_ms.cmp(&a.card.updated_at_ms))
        });
        tag_resonances.truncate(limit.max(1));

        Ok(CardAssociationsDto {
            target_id: target.id,
            target_title: target.title,
            collection_id: target.collection_id,
            date_key: target.date_key,
            explicit_links,
            children,
            tag_resonances,
        })
    }

    pub fn search_cards(
        &self,
        query: &str,
        collection_id: Option<&str>,
        only_news: bool,
        date_key: Option<&str>,
        limit: usize,
    ) -> Result<Vec<RelatedMatchDto>, String> {
        let snap = self.workspace_snapshot()?;
        let col_map: HashMap<&str, (&str, &str)> = snap
            .collections
            .iter()
            .map(|c| (c.id.as_str(), (c.title.as_str(), c.kind.as_str())))
            .collect();
        let tokens: Vec<String> = query
            .split(|c: char| c.is_whitespace() || c == ',' || c == '，')
            .map(|t| t.trim().to_lowercase())
            .filter(|t| !t.is_empty())
            .collect();

        let mut matches = Vec::new();
        for card in snap.cards {
            let (ctitle_ref, ckind_ref) = col_map
                .get(card.collection_id.as_str())
                .copied()
                .unwrap_or(("", "topic"));
            let ctitle = if ctitle_ref.is_empty() {
                card.collection_id.clone()
            } else {
                ctitle_ref.to_owned()
            };
            let ckind = ckind_ref.to_owned();
            if only_news && ckind != "news" {
                continue;
            }
            if let Some(cid) = collection_id.map(str::trim).filter(|s| !s.is_empty() && *s != "all")
                && card.collection_id != cid
            {
                continue;
            }
            if let Some(dk) = date_key.map(str::trim).filter(|s| !s.is_empty())
                && card.date_key != dk
            {
                continue;
            }

            let mut score = 0i64;
            let mut hit_tags = Vec::new();
            if tokens.is_empty() {
                score = 1;
            } else {
                let title_l = card.title.to_lowercase();
                let q_l = card.question.to_lowercase();
                let md_l = card.markdown.to_lowercase();
                let notes_l = card.notes.to_lowercase();
                let id_l = card.id.to_lowercase();
                for tok in &tokens {
                    if title_l.contains(tok) {
                        score += 12;
                    }
                    if card.tags.iter().any(|t| t.to_lowercase().contains(tok)) {
                        score += 10;
                        hit_tags.push(tok.clone());
                    }
                    if q_l.contains(tok) {
                        score += 7;
                    }
                    if id_l.contains(tok) || card.date_key.contains(tok) {
                        score += 6;
                    }
                    if md_l.contains(tok) || notes_l.contains(tok) {
                        score += 3;
                    }
                }
            }

            if score > 0 {
                matches.push(RelatedMatchDto {
                    card,
                    collection_title: ctitle,
                    collection_kind: ckind,
                    relation: "search-match".into(),
                    shared_tags: hit_tags,
                    score,
                });
            }
        }

        matches.sort_by(|a, b| {
            b.score
                .cmp(&a.score)
                .then_with(|| b.card.date_key.cmp(&a.card.date_key))
                .then_with(|| b.card.updated_at_ms.cmp(&a.card.updated_at_ms))
        });
        matches.truncate(limit.max(1));
        Ok(matches)
    }
}

fn shared_tags_ci(a: &[String], b: &[String]) -> Vec<String> {
    let generic = ["视频讲义", "讲义分章", "章节目录", "配套讲义", "daily-digest", "news"];
    let mut out = Vec::new();
    for ta in a {
        let tal = ta.trim().to_lowercase();
        if tal.is_empty() || generic.iter().any(|g| *g == tal) {
            continue;
        }
        if b.iter().any(|tb| tb.trim().to_lowercase() == tal) && !out.contains(ta) {
            out.push(ta.clone());
        }
    }
    out
}

fn normalize_list(items: Vec<String>) -> Vec<String> {
    let mut out = Vec::new();
    for raw in items {
        for part in raw.split(',') {
            let clean = part.trim();
            if !clean.is_empty() && !out.iter().any(|existing: &String| existing == clean) {
                out.push(clean.to_owned());
            }
        }
    }
    out
}

pub fn extract_domain(url: &str) -> String {
    let stripped = url
        .trim()
        .trim_start_matches("https://")
        .trim_start_matches("http://");
    stripped.split('/').next().unwrap_or("link").to_owned()
}

pub fn ffmpeg_bin() -> &'static str {
    for candidate in ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg"] {
        if Path::new(candidate).is_file() {
            return candidate;
        }
    }
    "ffmpeg"
}

pub fn ffprobe_bin() -> &'static str {
    for candidate in ["/opt/homebrew/bin/ffprobe", "/usr/local/bin/ffprobe"] {
        if Path::new(candidate).is_file() {
            return candidate;
        }
    }
    "ffprobe"
}

pub fn probe_video_duration_sec(path: &Path) -> Option<f64> {
    let out = Command::new(ffprobe_bin())
        .args([
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
        ])
        .arg(path)
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    String::from_utf8_lossy(&out.stdout)
        .trim()
        .parse::<f64>()
        .ok()
        .filter(|d| d.is_finite() && *d > 0.0)
}

fn probe_video_stream(path: &Path) -> Option<(String, String)> {
    let out = Command::new(ffprobe_bin())
        .args([
            "-v",
            "error",
            "-select_streams",
            "v:0",
            "-show_entries",
            "stream=codec_name,pix_fmt",
            "-of",
            "csv=p=0",
        ])
        .arg(path)
        .output()
        .ok()?;
    if !out.status.success() {
        return None;
    }
    let line = String::from_utf8_lossy(&out.stdout);
    let first_line = line.lines().next()?.trim();
    let mut parts = first_line.split(',');
    let codec = parts.next()?.trim().to_ascii_lowercase();
    let pix = parts.next().unwrap_or("").trim().to_ascii_lowercase();
    Some((codec, pix))
}
