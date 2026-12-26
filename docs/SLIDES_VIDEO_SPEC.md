# 结构化幻灯片（Slide Deck）与合成视频投递规范

当 AI Agent 在执行任务时需要将知识总结为**幻灯片讲义（Slides）**并进一步**合成讲解视频（Synthesized Video）**时，**不需要编写任何 HTML/网页代码**——直接按本规范提交结构化 JSON 幻灯片与视频文件，`crawler-shell` 前端原生提供幻灯片翻页器、旁白讲稿视图以及**视频章节时间戳联动播放器**。

---

## 1. 两阶段（或一步到位）投递流水线

### 方式 A：先交幻灯片总结，合成完视频后再追加挂载（推荐异步长任务）

1. **阶段 1（秒级产出讲义）**：将知识总结写成 `/tmp/deck.json`，调用 `card add-deck` 写入。用户立刻就能在页面上翻阅原生幻灯片：
   ```bash
   CLI="./bin/crawler-shell"

   "$CLI" --json card add-deck \
     --collection "topic-slug" \
     --id "topic-deck-v1" \
     --parent "topic-root-stage" \
     --order 5 \
     --title "4 步走通核心机制：从直观模型到工程落地" \
     --question "底层结构是如何一步步演化为完整架构方案的？" \
     --slides-file "/tmp/deck.json" \
     --notes "补充推导或阅读提示..." \
     --agent "lecture-agent" \
     --tags "slides,video"
   ```
2. **阶段 2（合成视频完成后原地挂载）**：根据同一份 `deck.json` 的画面脚本与 `narration` 旁白合成视频（如 `/tmp/lecture.mp4`），调用 `card attach-video` 挂载到同一张卡片 ID 上（SSE 自动推送刷新网页，切换为「视频 + 幻灯片联动」同屏视图）：
   ```bash
   "$CLI" --json card attach-video "topic-deck-v1" \
     --file "/tmp/lecture.mp4"
   ```

### 方式 B：幻灯片与视频已同时就绪，一步提交

```bash
"$CLI" --json card add-deck \
  --collection "topic-slug" \
  --id "topic-deck-v1" \
  --parent "topic-root-stage" \
  --title "4 步走通核心机制" \
  --slides-file "/tmp/deck.json" \
  --video "/tmp/lecture.mp4"
```

### 方式 C：纯独立视频卡片（无幻灯片，仅视频 + 笔记）

当任务直接产出一段独立渲染动画、录屏或讲解短片时，使用 `card add-video`（大体积本地 H.264 `.mp4` 可加 `--link` 零拷贝软链挂载）：

```bash
"$CLI" --json card add-video \
  --collection "topic-slug" \
  --id "render-clip-v1" \
  --parent "topic-root-stage" \
  --title "高采样离线渲染演示短片" \
  --question "核心算法在极端参数下的表现如何？" \
  --file "/tmp/showcase.mp4" \
  --caption "逐帧演化录制" \
  --notes "详细机制说明..." \
  --agent "video-agent"
```

---

## 2. 幻灯片 JSON 标准格式（`--slides-file`）

支持顶层直接为数组 `[...]` 或对象 `{ "slides": [...] }`。每页幻灯片（`SlideInputItem`）字段契约如下：

```json
{
  "slides": [
    {
      "title": "第 1 步：建立核心概念的直观心智模型",
      "subtitle": "Act 01 · 核心抽象拆解",
      "bullets": [
        "第一条核心论点（建议每页 2~4 条，简洁有力）",
        "第二条核心论点",
        "第三条核心论点"
      ],
      "callout": "y(t) = A · exp(-k · t)",
      "narration": "本页对应的口播旁白讲稿（同时可直接喂给 TTS 语音合成管线生成视频配音）。",
      "image_file": "/tmp/optional-slide-figure.png",
      "start_sec": 0.0
    }
  ]
}
```

| 字段 | 类型 | 必填 | 作用与渲染方式 |
| --- | --- | --- | --- |
| `title` | `string` | **是** | 幻灯片主标题（大字号醒目展示） |
| `subtitle` | `string` | 否 | 副标题 / 章节定位标签 |
| `bullets` | `string[]` | 否 | 结构化要点列表（渲染带高亮箭头的条目） |
| `callout` | `string` | 否 | 核心公式、定理框或代码片段（等宽深色高亮卡片展示） |
| `narration` | `string` | 否 | 口播讲稿 / 讲解词（底部展示 `🎙 旁白讲稿`，也作为合成视频的配音台本） |
| `image_file` | `string` | 否 | 本地配图路径（如 `/tmp/fig1.png`），CLI 会**自动复制摄入** `.local-data/media/` 并绑定到该页幻灯片 |
| `start_sec` | `number` | 否 | 该页幻灯片在合成视频中的起始秒数（如 `0.0`, `12.5`）。填写后，用户点击页码或 `⏱ 播放本页对应视频` 按钮会直接驱动上方 `<video>` 跳转到对应时间戳播放！ |

---

## 3. 视频格式处理与浏览器兼容方案（服务端已内置自动化）

AI 工具链（如 Python `ffmpeg` 管道、Manim、Remotion、OpenCV、录屏工具）产出的原始视频往往存在浏览器兼容性陷阱（例如 RGB 直转 H.264 默认生成 `yuv444p` 导致 Safari/WebKit 黑屏、缺少 `faststart` 导致无法流式拖动进度条、`.mkv`/`.mov` 容器不统一、奇数像素宽高报错、或忘记生成封面图）。

`crawler-shell` 在 `card add-video`、`card add-deck --video` 与 `card attach-video` 中已内置完整的**本地视频摄入规范化流水线**：

1. **格式探测与自动转码（基于本机 `ffprobe` / `ffmpeg`）**
   - **原生 `.webm`（VP8 / VP9 / AV1）**：直接保留 `.webm`。
   - **已是 `h264 + yuv420p` 的 `.mp4` / `.m4v`**：秒级无损重写 `-c copy -movflags +faststart`，将 `moov` 元数据移至文件头部。
   - **其他容器或像素格式（`.mkv`、`.mov`、`.avi`、HEVC、`yuv444p` 等）**：自动转码为全平台浏览器 100% 兼容的 `H.264 (yuv420p) + AAC + faststart` `.mp4`，并自动将奇数宽高规整为偶数像素（`trunc(iw/2)*2`）。
2. **自动抽帧生成封面（Auto-Poster）**
   - 若调用 CLI 时未传 `--poster`，自动从视频 `0.5s`（短片回退 `0s`）抽取高清 `.png` 首帧存入 `.local-data/media/<id>-auto-poster.png`，避免网页视频未播放时一片漆黑。
3. **HTTP `206 Partial Content` Range 流式播放**
   - `/local-media/*` 原生支持字节范围请求（`Accept-Ranges: bytes`），长视频点击任意幻灯片章节时间戳均可瞬时跳转（Seek），无需等待整段视频下载完毕。

---

## 4. 讲解视频工程目录一键生成可阅读图文页（`lecture import`）

对于包含 `video/*.mp4`、`build/tl*.json`（或 `tts/script.json` + `video/*.srt`）、`video/封面_16x9.png`、`video/标题与描述.md` 以及可选根目录配套 `<讲义手册>.md` 的本地讲解视频工程目录，无需手工拼装 `deck.json`，在视频渲染完成后直接执行一行命令即可发布为**图文并茂、与视频时间戳双向联动的可阅读页面**：

```bash
CLI="./bin/crawler-shell"

# 1. 导入单个刚渲染完成的视频讲义工程（幂等更新；自动按关键词归类专题集合，也可手动传 --collection / --parent）
"$CLI" --json lecture import "/path/to/lectures/<slug>"

# 2. 扫描或批量导入整个视频工作区中的全部既有视频项目（亦可通过环境变量 CRAWLER_SHELL_LECTURES_DIR 指定默认根目录）
"$CLI" lecture scan "/path/to/lectures"
"$CLI" --json lecture import-all "/path/to/lectures"
```

### 自动化处理细节

1. **零拷贝视频挂载（默认符号链接）**：默认将高清 1080p `.mp4`（自动跳过 `*_part*.mp4` 分P切片，并在同目录存在标准 2D 成片时自动过滤 `*_180_LR` / `*_3D_LR` / `VR180` 等双目立体导出变体）以 Unix 符号链接挂载至 `.local-data/media/<id>-lecture.mp4`，不占用额外数 GB 磁盘空间，同时完整支持 `/local-media/*` HTTP `206 Range` 流式拖动；若需物理拷贝/重封装可加 `--copy-video`。若长篇配套讲义已另行按章节拆分为子卡片，可加 `--omit-companion-notes` 避免在讲义卡片底部重复拼接全文。
2. **并行抽取高清幻灯片插图**：根据 `tl*.json`（或 `script.json` + `.srt` 单调对齐时间轴）定位每个分镜动画定格时刻，8 线程并发调用 `ffmpeg` 抽取 `1280x720` 高清 `.jpg` 幻灯片插图缓存在 `.local-data/media/`（重复导入自动命中缓存，加 `--refresh-frames` 可强制重抽）。
3. **三种阅读/观看视图自由切换（默认「精读伴图」）**：
   - **精读伴图（默认）**：视频播放器默认折叠不占地，正文按「幕」聚合标题并在右侧对齐 `152px` 固定 `16:9` 缩略图轨（点击小图可原位放大），点击任意小节 `播放 MM:SS` 自动展开播放器并跳转对应时间点，底部完整渲染 Markdown + KaTeX 配套讲义与参考文献。
   - **纯文字**：隐藏所有配图，专注高密度文字与公式阅读。
   - **逐页翻页**：单页幻灯片前后翻页检视。
