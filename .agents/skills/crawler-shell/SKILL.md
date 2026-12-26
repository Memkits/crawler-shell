---
name: crawler-shell
description: Curate AI-collected messages, research notes, generated images, videos, and interactive HTML/Canvas/video mini-pages into organized collections in the local crawler-shell service. Use whenever the user asks to collect, archive, visualize, or publish research notes, media assets, or standalone HTML/Canvas/timeline widgets into crawler-shell instead of dumping them inline in chat.
---

# Crawler Shell — Agent Curation & Media Docking Skill

`crawler-shell` is a local multimodal knowledge & artifact hub backed by **UnionID** (`redb` algebraic-data-type storage) and a **Calcit + Respo** web workspace with real-time SSE auto-refresh.

Before producing complex collections or interactive HTML/Canvas/video widgets, consult the repository's specifications:
- Role & boundary overview: [`AGENTS.md`](../../../AGENTS.md)
- Collection & card taxonomy: [`docs/CURATION_SPEC.md`](../../../docs/CURATION_SPEC.md)
- Structured Slide Deck JSON & Video synthesis pipeline: [`docs/SLIDES_VIDEO_SPEC.md`](../../../docs/SLIDES_VIDEO_SPEC.md)
- HTML / Canvas interactive iframe protocol & starter template: [`docs/CANVAS_MEDIA_SPEC.md`](../../../docs/CANVAS_MEDIA_SPEC.md)
- Full CLI & HTTP API reference: [`docs/AGENT_CLI.md`](../../../docs/AGENT_CLI.md)

## Critical Rules

1. **Data-Only Producer Role**: Unless explicitly asked to modify `crawler-shell` itself, do **not** edit `calcit.cirru`, `src/`, or `db/`.
2. **Strict Git Privacy Boundary**: Never write scraped notes, images, videos, or generated `.html` pages into tracked Git directories. Build temporary files in `/tmp/<slug>/` (or your conversation scratch directory) and ingest them via `./bin/crawler-shell`, which copies assets into gitignored `.local-data/` and triggers instant SSE live refresh in open browser tabs.
3. **Idempotent Evolution via `--id`**: Always pass semantic kebab-case `--id <slug>` when creating collections and cards so subsequent refinements `upsert` in place rather than creating duplicate cards.
4. **Hierarchical Concept Trees (`--parent`, `--related`, `--question`, `--notes`)**:
   - Inspect existing trees first with `"$CLI" card tree --collection <col-id>`.
   - Keep 1–3 top-level entry concepts per collection (no `--parent`), and attach deeper sub-concepts layer by layer via `--parent <parent-card-id>` and `--order 10,20,...`.
   - Always supply `--question "为什么...？"` as the curiosity hook on every concept card, and attach `--notes "..."` (or `--notes-file`) directly onto `card add-frame` Canvas cards so visual experimentation and conceptual derivation stay unified on one node.
   - Inside Canvas `<iframe>` demos, buttons can trigger host drill-down directly via `window.parent.postMessage({ type: "crawler-shell:navigate", cardId: "<target-id>" }, "*")`.

## Standard Workflow

```bash
CLI="./bin/crawler-shell"

# 0. 若用户在网页中划词、Option+点击或点了「引用」，无需用户复制粘贴，直接读取当前界面锁定靶点！
"$CLI" --json focus

# 1. Inspect running status & existing collections first (reuse matching collections!)
"$CLI" --json status
"$CLI" --json collection list

# 2. Create or upsert a thematic collection
"$CLI" --json collection create \
  --id "webgpu-experiments" \
  --title "WebGPU 与流体渲染实验" \
  --topic "visual-canvas" \
  --summary "Agent 收集的论文摘要、渲染视频与可交互 Canvas 沙盒" \
  --tags "webgpu,shader,canvas" \
  --status "active"
```

### Daily News Channels, Date Digests & Focal Point Deep-Dives (`news`)

When curating daily or periodic news briefings instead of dumping links in chat:

```bash
CLI="./bin/crawler-shell"

# 1. Inspect or pre-register news category channels (`Collection.kind = "news"`)
"$CLI" --json news channel list
"$CLI" --json news channel register \
  --id "news-pl" \
  --title "编程语言与运行时简报" \
  --topic "programming-languages" \
  --summary "每日追踪关键版本、类型系统与运行时进展" \
  --tags "compiler,type-system,runtime" \
  --pinned

# 2. Search existing news & permanent knowledge cards to build associative `--related` links
"$CLI" --json news search "compiler async" --limit 8

# 3. Hang concise daily news items under `<channel>` + `YYYY-MM-DD` (auto-creates the date digest card)
"$CLI" --json news item add \
  --channel "news-pl" \
  --date "2026-12-27" \
  --id "news-pl-20261227-story1" \
  --title "简明新闻标题" \
  --takeaway "1-2 句精炼核心看点（直接在简报时间线展示）" \
  --url "https://example.com/source" \
  --markdown-file "/tmp/story1-context.md" \
  --related "existing-card-id" \
  --tags "compiler,async"

# 4. Run targeted follow-up searches on key concepts inside an item and attach focal deep-dive cards
"$CLI" --json news expand \
  --item "news-pl-20261227-story1" \
  --id "news-pl-20261227-story1-point1" \
  --point "焦点深挖：关键概念背景与底层机制" \
  --takeaway "针对该点的浓缩结论" \
  --markdown-file "/tmp/point1-notes.md" \
  --related "related-card-id"

# 5. Or batch-import full daily briefings (channel + date digest + items + nested expansions) from one JSON file
"$CLI" --json news import --file "/tmp/daily-briefing.json"

# 6. Query associative graph (explicit links + focal sub-cards + shared-tag resonances)
"$CLI" --json card related "news-pl-20261227-story1"
```

- **Inline Card Wiki-Links in Markdown**: Inside any card or news item Markdown body, write `[《Target Title》](card:<target-card-id>)` to render a clickable chip that opens `<target-card-id>` directly in the adjacent reading column (or side-by-side with the news item from the Daily News Feed).

### Adding Multimodal Cards

- **Rendered Video Lecture Directory -> Readable Illustrated Page (`lecture import`)**:
  - Whenever a video lecture folder `<lectures-root>/<slug>` (containing `video/*.mp4`, `build/tl*.json` or `tts/script.json` + `.srt`, `video/封面_16x9.png`, `video/标题与描述.md`, and optional `<Companion_Guide>.md`) finishes rendering, publish it as an illustrated reading page with one command:
    ```bash
    "$CLI" --json lecture import "/path/to/lectures/<slug>"
    # Optional flags: --collection <col-id> --parent <card-id> --id <slug> --granularity beat|scene --copy-video --refresh-frames
    # Scan or batch-import an entire workspace:
    "$CLI" --json lecture scan "/path/to/lectures"
    "$CLI" --json lecture import-all "/path/to/lectures"
    ```
  - Extracts `1280x720` slide keyframe illustrations per beat, zero-copy symlinks the `.mp4` into `.local-data/media/`, attaches companion Markdown handbooks, and defaults to **📖 图文长卷阅读** mode with chapter TOC + click-section-to-seek video playback.
- **Structured Slide Deck + Synthesized Video (`card add-deck` & `card attach-video`)**:
  - Do **not** build an HTML page just to present slides! Write structured JSON (`{"slides": [{"title": "...", "subtitle": "...", "bullets": ["..."], "callout": "formula/code", "narration": "voiceover script", "image_file": "/tmp/optional.png", "start_sec": 0.0}]}`) and ingest with `card add-deck --slides-file /tmp/deck.json` (optionally passing `--video /tmp/video.mp4` upfront, or attaching the synthesized video later via `card attach-video <card-id> --file /tmp/video.mp4`).
  - The backend automatically normalizes arbitrary video containers/pixel-formats (including `yuv444p`, `.mov`, `.mkv`) into universal browser-safe `H.264 yuv420p + faststart` `.mp4`, auto-extracts a PNG poster frame if `--poster` is omitted, and streams via HTTP `206 Range` with click-slide-to-seek timestamp sync (`start_sec`).
- **Note (`card add-note`)**: Distilled takeaways (`--markdown-file /tmp/note.md` or `--markdown "..."`).
- **Interactive HTML / Canvas / Video Stage (`card add-frame`)**:
  - Single file (`--html-file /tmp/widget.html`) or multi-file folder (`--dir /tmp/stage-dir --entry index.html`, using relative `./...` asset paths).
  - Host injects `?mode=card` (inline card), `?mode=fullscreen` (modal inspector), or `?mode=standalone` (new tab) into the iframe URL: read `new URLSearchParams(location.search).get("mode")` to adapt controls/sidebars!
  - Use `ResizeObserver` + `devicePixelRatio` on `<canvas>`, explicit light white/gray studio background (`#ffffff` / `#f8fafc` with `#1e293b` dark slate text, matching the host white cards), **muted audio by default**, and pause heavy `requestAnimationFrame` loops when `document.hidden` is true.
  - Large videos ingested via `card add-video` expose same-origin `/local-media/<file>` URLs (HTTP `206 Range` enabled) that `/local-frames/<id>/` Canvas apps can load directly in `<video>` elements without CORS issues.
- **Image (`card add-image`)**: `--file /tmp/fig.png --caption "..."`.
- **Video (`card add-video`)**: `--file /tmp/clip.mp4 --poster /tmp/thumb.png --caption "..."`.
- **Source Link (`card add-link`)**: `--url "https://..." --excerpt "..."`.
