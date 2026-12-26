# HTML / Canvas / 视频交互媒介子页面对接规范（Canvas & Interactive Media Spec）

`crawler-shell` 不仅把卡片当作静态图文列表，更重要的是支持通过同源受控 `<iframe>`（`CardPayload::HtmlFrame`）挂载**局部微型网页应用**——例如 Canvas 2D/WebGL/WebGPU 交互模拟、参数化动态图解、多章节交互式视频/音频分镜、前后对比滑块（Before/After Slider）、以及带时间轴的生成式动效媒介。

为确保不同 Agent 生成的 HTML/Canvas 子页面在工作台的**卡片流视图**、**全屏检视弹窗**与**独立标签页**中都能稳定运行、互不污染且体验一致，请遵循本规范。

---

## 1. 存储隔离与目录组织协议

> [!CAUTION]
> **严禁在 Git 仓库目录内直接创建业务 HTML/JS/媒体文件。**
> 请始终在 `/tmp/<your-slug>/`（或 Agent 会话的 scratch 临时目录）生成文件，然后调用 `./bin/crawler-shell card add-frame` 摄入。CLI 会将文件安全复制到已 gitignore 的 `.local-data/frames/<card-id>/` 并交由后端在 `/local-frames/<card-id>/` 同源托管。

### 模式 A：零依赖单文件子页面（`--html-file`）

适合纯 Canvas 算法动画、自包含 SVG/图表交互小部件：

```bash
./bin/crawler-shell --json card add-frame \
  --collection "ai-visual-lab" \
  --id "wave-interference-v1" \
  --title "双波源相位干涉交互推演" \
  --html-file "/tmp/wave-interference.html" \
  --height 400 \
  --summary "调节频率与波源间距，实时观察干涉条纹变化" \
  --agent "canvas-agent" \
  --tags "canvas,physics,interactive"
```

### 模式 B：多文件富媒介子项目（`--dir <folder> --entry index.html`）

适合包含拆分脚本、样式表、关键帧 JSON 数据、着色器文件或局部贴图/音效的交互式媒介：

```text
/tmp/interactive-video-stage/
├── index.html          # 入口页面（通过相对路径引用同目录资源）
├── style.css           # ./style.css
├── stage.js            # ./stage.js
├── chapters.json       # ./chapters.json（时间轴章节、字幕、标注点坐标）
└── assets/
    └── overlay.svg     # ./assets/overlay.svg
```

摄入命令：

```bash
./bin/crawler-shell --json card add-frame \
  --collection "ai-visual-lab" \
  --id "interactive-video-stage" \
  --title "多章节交互式视频解析台" \
  --dir "/tmp/interactive-video-stage" \
  --entry "index.html" \
  --height 480 \
  --summary "点击章节标记跳转时间点，支持 Canvas 实时标注层开关" \
  --agent "media-director" \
  --tags "video,canvas,timeline"
```

- **路径铁律**：多文件目录内部资源**一律使用相对路径 `./...`**（如 `./stage.js`、`./chapters.json`），这样无论挂载在 `/local-frames/<id>/index.html` 还是带查询参数 `?mode=card` 都能准确解析。

### 模式 C：Canvas 子页面同源联动大体积视频 / 图片（`/local-media/*` 互操作）

如果你需要制作**“视频 + Canvas 实时特效/交互标注/分镜控制”**媒介，且底层 `.mp4` / `.webm` 视频文件较大（需要 HTTP `206 Range` 流式拖动且可能被多处复用）：

1. 先用 `card add-video`（或观察已有视频卡片返回的 `media_url`）将大视频摄入 `.local-data/media/`：
   ```bash
   # 返回 JSON 中的 "media_url" 形如 "/local-media/demo-clip-raw.mp4"
   ./bin/crawler-shell --json card add-video \
     --collection "ai-visual-lab" \
     --id "demo-clip-raw" \
     --title "原始渲染视频素材" \
     --file "/tmp/render.mp4"
   ```
2. 由于 `/local-frames/*` 与 `/local-media/*` **完全同源**，你的 `frame` 子页面中可以直接用 `<video src="/local-media/..." crossorigin="anonymous">` 加载该视频流，并用 Canvas `ctx.drawImage(videoEl, ...)` 进行像素级合成、热点点击交互或自定义分镜时间轴控制，零跨域报错、且完整享受服务端 `Range` 分片流式加载！

---

## 2. 宿主 ↔ 子页面运行环境与视口对接协议

### 2.1 Sandbox 与同源能力

工作台挂载子页面的 `<iframe>` 属性为：

```html
<iframe
  src="/local-frames/<card-id>/index.html?mode=card&r=0"
  sandbox="allow-scripts allow-same-origin"
  loading="lazy"
></iframe>
```

- **允许**：ES Modules、Canvas 2D、WebGL / WebGPU、WebAudio、`fetch('./chapters.json')`、`fetch('/local-media/...')`、`localStorage`（建议键名加 `cs:<card-id>:` 前缀避免同源冲突）。
- **禁止**：弹窗劫持（无 `allow-popups`）、顶层导航跳转（无 `allow-top-navigation`）、自动阻塞式 `alert()` / `prompt()`。

### 2.2 `?mode=` 视图模式感知协议（已内置支持）

宿主工作台在渲染 `<iframe>` 时会自动注入 `mode` 查询参数，子页面可通过 `URLSearchParams` 读取当前所处容器形态并自适应 UI 密度：

| `mode` 参数值 | 触发位置 | 容器典型尺寸 | 子页面推荐 UI 策略 |
| --- | --- | --- | --- |
| `card` | 集合卡片网格 / 单流内嵌态 | 宽 `420px ~ 900px`，高 `--height`（常为 `320px ~ 480px`） | **紧凑模式**：突出核心画布与 2~3 个高频交互按钮（播放/暂停、模式切换），隐藏冗长参数面板 |
| `fullscreen` | 用户点击卡片「全屏检视 / 放大」弹窗 | 宽 `~1240px`，高 `720px` | **展开模式**：可展示完整时间轴、多参数调节侧栏、实时数值探针或详细图例 |
| `standalone` | 用户点击「独立打开 ↗」新浏览器标签页 | `100vw × 100vh` | **完整独立应用模式**：铺满整个浏览器视口 |

读取示例：

```js
const params = new URLSearchParams(window.location.search);
const viewMode = params.get("mode") || "standalone"; // "card" | "fullscreen" | "standalone"
document.documentElement.dataset.mode = viewMode;
```

### 2.3 子页面驱动宿主下钻跳转协议（`postMessage` 桥接，已内置支持）

当用户在操作 Canvas 交互画布时发现了某个子概念按钮或图形热点，子页面可以直接通知外层 `crawler-shell` 工作台**下钻跳转到任意目标知识点卡片**（支持跨专题跳转，且自动压入工作台的「← 返回上一层」历史栈）：

```js
// 1. 让外层工作台立即深潜至目标卡片 ID
function jumpToConcept(cardId) {
  window.parent.postMessage(
    { type: "crawler-shell:navigate", cardId },
    "*"
  );
}

// 2. 将用户在 Canvas 内选中的图形节点、参数状态或坐标上报给外层「🎯 AI 提示词桥接台」与 `crawler-shell focus`
function sendStateToAiPrompt(cardId, label, selectedText) {
  window.parent.postMessage(
    { type: "crawler-shell:context", cardId, zone: "frame", label, selectedText },
    "*"
  );
}
```

### 2.4 响应式尺寸与高分屏（Retina / DPI）规范

- **显式声明亮色白卡背景与深色墨水文字**：宿主工作台采用**浅灰底（`#f2f4f8`）+ 纯白卡片（`#ffffff`）**亮色主题，子页面必须在 `body` 与 `<canvas>` 上显式使用清爽亮色背景（推荐纯白 `#ffffff` 或极浅灰 `#f8fafc`，工具栏 `#f8fafc` + 细边框 `#e2e8f0`，正文 `#1e293b` / `#0f172a`），严禁使用突兀的纯黑/深蓝黑背景（`#0b1020` / `#0f172a`），确保展开画布时与白卡阅读流浑然一体。
- **禁止写死像素宽高**：`<canvas>` 必须随父容器弹性伸缩（`flex: 1; width: 100%; height: 100%`），并通过 `ResizeObserver` 同步物理像素（乘以 `Math.min(window.devicePixelRatio || 1, 2)`），保证从卡片切到全屏检视时画布清晰且不拉伸变形。

---

## 3. 音频、播放与性能守则（多媒体必读）

一个集合页面中可能同时展示多张 `frame` 与 `video` 卡片，必须避免互相抢占资源或制造噪音：

1. **默认静音铁律（Muted by Default）**
   - 任何包含 `<audio>`、有声 `<video>` 或 `AudioContext` 合成音效的子页面，**初始加载时必须处于静音或暂停状态**，在工具栏提供清晰的 `▶ 播放` 与 `🔇/🔊 声音` 切换按钮，由用户点击触发 `AudioContext.resume()` 或取消静音。
2. **不可见时自动降频 / 暂停**
   - 持续运行 `requestAnimationFrame` 的重负载物理模拟或着色器，应监听 `document.addEventListener("visibilitychange", ...)` 与 `IntersectionObserver`；当 `document.hidden` 为 `true` 时暂停循环，节省 CPU/GPU。
3. **不强依赖受阻外网 CDN**
   - 优先使用原生 Canvas / SVG / CSS / Web APIs 编写零外部依赖的自包含页面；如确需第三方库（如 Three.js / D3 / Chart 库），建议在构建临时目录时将对应 ESM bundle 一并放入 `/tmp/<dir>/vendor/` 并通过 `--dir` 本地摄入，确保离线与长期归档永远可打开。

---

## 4. 标准脚手架模板：带时间轴与模式感知的 Canvas 交互媒介

Agent 在生成动态演示、交互式分镜或模拟推演页面时，可直接以此模板为骨架填入具体渲染逻辑：

```html
<!doctype html>
<html lang="zh-CN">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Interactive Canvas Stage</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    html, body {
      width: 100%;
      height: 100%;
      overflow: hidden;
      background: #ffffff;
      color: #1e293b;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", system-ui, sans-serif;
    }
    .stage-root { display: flex; flex-direction: column; width: 100%; height: 100%; background: #ffffff; }
    .hud-top {
      display: flex; align-items: center; justify-content: space-between; gap: 8px;
      padding: 8px 12px; background: #f8fafc;
      border-bottom: 1px solid #e2e8f0; font-size: 12px; color: #334155;
    }
    .viewport { position: relative; flex: 1; min-height: 0; display: flex; background: #ffffff; }
    canvas { width: 100%; height: 100%; display: block; background: #ffffff; }
    /* 仅在 fullscreen / standalone 模式下展开高级侧栏 */
    .inspector {
      width: 240px; padding: 12px; background: #f8fafc;
      border-left: 1px solid #e2e8f0; font-size: 12px; color: #334155;
      overflow-y: auto;
    }
    html[data-mode="card"] .inspector { display: none; }
    .timeline-bar {
      display: flex; align-items: center; gap: 10px; padding: 8px 12px;
      background: #f8fafc; border-top: 1px solid #e2e8f0;
      font-size: 12px; color: #334155;
    }
    button {
      background: #ffffff; color: #334155; border: 1px solid #cbd5e1;
      border-radius: 6px; padding: 4px 10px; font-size: 12px; cursor: pointer;
    }
    button:hover { background: #f1f5f9; color: #0f172a; }
    input[type="range"] { flex: 1; accent-color: #2563eb; cursor: pointer; }
    .time-readout { font-family: ui-monospace, SFMono-Regular, Menlo, monospace; color: #64748b; min-width: 84px; text-align: right; }
  </style>
</head>
<body>
  <div class="stage-root">
    <div class="hud-top">
      <div><strong id="stageTitle">交互分镜舞台</strong> · <span id="chapterLabel" style="color:#38bdf8">第 1 幕</span></div>
      <div style="display:flex; gap:6px;">
        <button id="playBtn">⏸ 暂停</button>
        <button id="resetBtn">↺ 重置</button>
      </div>
    </div>

    <div class="viewport">
      <canvas id="stageCanvas"></canvas>
      <aside class="inspector">
        <div style="font-weight:600; margin-bottom:8px; color:#93c5fd;">参数检视面板（全屏态可见）</div>
        <div id="metricsBox" style="color:#94a3b8; line-height:1.6;"></div>
      </aside>
    </div>

    <div class="timeline-bar">
      <input id="scrubber" type="range" min="0" max="1000" value="0" />
      <span class="time-readout" id="timeText">0.0s / 12.0s</span>
    </div>
  </div>

  <script>
    const mode = new URLSearchParams(location.search).get("mode") || "standalone";
    document.documentElement.dataset.mode = mode;

    const DURATION_SEC = 12.0;
    let playing = true;
    let currentSec = 0;
    let lastTs = performance.now();

    const canvas = document.getElementById("stageCanvas");
    const ctx = canvas.getContext("2d");
    const scrubber = document.getElementById("scrubber");
    const playBtn = document.getElementById("playBtn");
    const timeText = document.getElementById("timeText");
    const chapterLabel = document.getElementById("chapterLabel");
    const metricsBox = document.getElementById("metricsBox");

    let logicalW = 300, logicalH = 200, dpr = 1;
    function syncSize() {
      const rect = canvas.getBoundingClientRect();
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      logicalW = Math.max(1, rect.width);
      logicalH = Math.max(1, rect.height);
      canvas.width = Math.round(logicalW * dpr);
      canvas.height = Math.round(logicalH * dpr);
    }
    new ResizeObserver(syncSize).observe(canvas);
    syncSize();

    playBtn.onclick = () => {
      playing = !playing;
      playBtn.textContent = playing ? "⏸ 暂停" : "▶ 播放";
    };
    document.getElementById("resetBtn").onclick = () => { currentSec = 0; };
    scrubber.oninput = () => {
      currentSec = (Number(scrubber.value) / 1000) * DURATION_SEC;
    };

    function drawScene(tSec) {
      ctx.save();
      ctx.scale(dpr, dpr);
      ctx.fillStyle = "#ffffff";
      ctx.fillRect(0, 0, logicalW, logicalH);

      // TODO: 在此替换为具体的分镜绘制、数据动画或 video 帧合成逻辑
      const progress = tSec / DURATION_SEC;
      const cx = logicalW * (0.2 + 0.6 * progress);
      const cy = logicalH * 0.5 + Math.sin(tSec * 2.4) * (logicalH * 0.22);
      ctx.beginPath();
      ctx.fillStyle = "#2563eb";
      ctx.arc(cx, cy, 22, 0, Math.PI * 2);
      ctx.fill();

      ctx.restore();
      chapterLabel.textContent = progress < 0.5 ? "第 1 幕：初始演化" : "第 2 幕：稳态收敛";
      if (mode !== "card") {
        metricsBox.textContent = `mode=${mode}\nt=${tSec.toFixed(2)}s\nviewport=${Math.round(logicalW)}x${Math.round(logicalH)}`;
      }
    }

    function loop(now) {
      const dt = Math.min(0.1, (now - lastTs) / 1000);
      lastTs = now;
      if (playing && !document.hidden) {
        currentSec = (currentSec + dt) % DURATION_SEC;
        scrubber.value = String(Math.round((currentSec / DURATION_SEC) * 1000));
      }
      timeText.textContent = `${currentSec.toFixed(1)}s / ${DURATION_SEC.toFixed(1)}s`;
      drawScene(currentSec);
      requestAnimationFrame(loop);
    }
    requestAnimationFrame(loop);
  </script>
</body>
</html>
```
