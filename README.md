# Crawler Shell

本地运行的多模态 AI 知识整理、多层级阅读与交互媒介组合工作台。当 AI Agent 持续收集信息、整理研究推导，或产出图片、讲解视频、结构化幻灯片（Slide Deck）与 HTML5 Canvas 交互小页面时，`crawler-shell` 将它们按**话题集合（Collections）**与**多层级知识树卡片（Cards）**结构化收纳，避免复杂多模态产物淹没在单一聊天流中，同时严格确保**任何业务数据绝不混入公共 Git 代码仓库**。

---

## 核心特性

1. **灰阶白卡与多栏横向展开阅读界面（Calcit + Respo）**
   - **双态栅格布局**：未点开具体卡片时呈现等高响应式卡片栅格总览（CSS Grid）；点击任意节点后向右逐层展开多栏阅读白卡（支持 20+ 层深潜对照阅读、单栏 `640px / 880px` 加宽切换与顶部单行路径快跳）。
   - **间歇式多级子目录**：任意层级的卡片均可随时挂载子节点并自动呈现规整的「本节下属目录」栅格，支持“目录 → 正文 → 子目录 → 正文/实验”自由发散。
   - **以文字阅读为中心**：内置离线打包的 **GFM Markdown + KaTeX 数学公式**渲染（[`md_bridge.mjs`](md_bridge.mjs)）；交互式 Canvas `<iframe>` 与配套视频默认收拢为轻量折叠卡片，幻灯片讲义默认采用「正文 + 右侧 `16:9` 缩略图双轨伴读」（支持一键切纯文字或逐页模式），不挤占阅读视野。
   - **零抖动体验**：固定 `52px` 顶栏、固定栅格列宽、`scrollbar-gutter: stable`、`16:9` 图像预留比、初次加载骨架屏与 `150ms` 纯透明度淡入。
2. **界面操作 → AI 提示词秒级桥接（UI-to-Prompt & `focus`）**
   - 在任意卡片正文中**划词选中文字**（弹出悬浮复制条）、**`Option(Alt) + 点击` 段落/公式**，或点击各卡片/小节右上角的**「引用」**按钮，即可一键复制包含精确 `collection_id`、`card_id`、小节序号、视频秒数与原文引用的结构化提示词（含“深潜延伸子卡”与“原地修订”快捷模板）。
   - 每次捕获同时自动同步至后端 `/api/focus`（落盘 `.local-data/focus.json`），AI Agent 无需用户粘贴即可通过 `./bin/crawler-shell --json focus` 直接读取用户在网页上锁定的位置。
3. **结构化幻灯片、合成视频规范化与视频工程一键转图文页**
   - 无需编写 HTML 即可通过 `card add-deck` + `card attach-video` 提交结构化幻灯片 JSON 与合成视频（服务端自动借助 `ffmpeg` 规范化为全浏览器兼容的 `H.264 yuv420p + faststart` `.mp4`、自动抽帧封面并支持 HTTP `206 Partial Content` 拖动跳转）。
   - 提供 `lecture scan / import / import-all`，可将完整讲解视频工程目录（含 `video/*.mp4`、`build/tl*.json` 或 `tts/script.json` + `.srt`、封面与配套 `.md` 讲义）自动零拷贝挂载并并行抽取高清分镜插图，生成图文与视频时间戳双向联动的阅读页。
4. **公共 GitHub 代码与本地业务数据严格物理隔离**
   - Git 仓库仅保存平台源码、声明式空 Schema 与规范文档；所有运行时数据库（`.local-data/db/crawler.redb`）、焦点状态（`.local-data/focus.json`）、图片/视频（`.local-data/media/`）与子页面（`.local-data/frames/`）全部位于已 `.gitignore` 的 `.local-data/`。

---

## 架构与技术选型

| 层级 | 选型 | 选型说明 |
| --- | --- | --- |
| **前端网页** | **Calcit `0.80.5` + Respo + Reel + Vite `8`** | 结构化 Snapshot（`calcit.cirru`）、静态类型检查（`--check-only`）、Typed Reel 状态管理、`js-ffi` 宿主桥接与 Keyed `list->` 保活渲染；通过 SSE（`/api/events`）+ 2s 版本号轮询实现 CLI 写入后毫秒级无感刷新。 |
| **数据库** | **UnionID (`0.14.0` / `redb`)** | 本地单文件嵌入式存储，零外部守护进程；原生支持代数数据类型（`enum CardPayload` 区分 `Note` / `Deck` / `HtmlFrame` / `Video` / `Image` / `Link`）与管道查询，Schema 定义与迁移位于 [`db/`](db/)。 |
| **后端与双模 CLI** | **Rust (`axum` + `tower-http` + `unionid` + `clap`)** | 单一二进制同时提供 HTTP/SSE API、支持 `206 Range` 的 `/local-media/*` 与同源受控 `/local-frames/*` 服务，以及双模 CLI（后台服务在线时走 `remote-http` 触发网页实时推送并规避 `redb` 单写者锁冲突；服务未启动时自动回退 `embedded-redb` 直写本地库）。 |

---

## 快速开始

### 1. 环境依赖

- Rust 工具链（`cargo`，Rust 2024 edition）
- Calcit `0.80.5`（`calcit`、`caps`）与可选 `unionid` CLI
- Node.js + Yarn `4.x`
- 可选：`ffmpeg` / `ffprobe`（用于视频格式自动转码规范化与讲义关键帧抽取）

### 2. 编译与校验

```bash
# 校验 UnionID 数据库 Schema（如已安装 unionid CLI）
unionid project check --dir db

# 编译 Rust 后端与 CLI
cargo build

# 安装前端依赖、执行 Calcit 严格类型检查与单元测试并构建生产包
yarn install
calcit calcit.cirru --check-only --all-defs --include-tests --summary-only
calcit calcit.cirru test --require-match
yarn release
```

### 3. 启动服务

**单端口一体化运行（已执行 `yarn release` 构建 `dist/`）：**

```bash
./bin/crawler-shell serve --addr 127.0.0.1:4310
# 浏览器打开 http://127.0.0.1:4310（如需在空库注入最小示例可加 --seed-if-empty）
```

**前后端热更新联调模式：**

```bash
# 终端 1：启动后端 API 与静态媒资服务
./bin/crawler-shell serve --addr 127.0.0.1:4310

# 终端 2：编译 Calcit 到 js-out/ 并启动 Vite HMR 开发服务器（http://127.0.0.1:3000）
yarn compile
yarn dev
```

---

## Agent 接入与文档导航

外部 AI Agent 向工作台写入知识或开发子页面时，请先阅读 [`AGENTS.md`](AGENTS.md)：

- **Agent 角色分流与开发契约**：[`AGENTS.md`](AGENTS.md)
- **集合规划、多模态选型与多层级知识树规范**：[`docs/CURATION_SPEC.md`](docs/CURATION_SPEC.md)
- **结构化幻灯片（Deck）、视频转码与视频讲义工程导入规范**：[`docs/SLIDES_VIDEO_SPEC.md`](docs/SLIDES_VIDEO_SPEC.md)
- **HTML / Canvas 交互子页面视口协议与亮色模板**：[`docs/CANVAS_MEDIA_SPEC.md`](docs/CANVAS_MEDIA_SPEC.md)
- **CLI 命令全集与 HTTP/SSE 接口参考**：[`docs/AGENT_CLI.md`](docs/AGENT_CLI.md)
- **内置 Agent Skill**：[`.agents/skills/crawler-shell/SKILL.md`](.agents/skills/crawler-shell/SKILL.md)

### 常用 CLI 速览

```bash
# 查看服务状态与卡片统计
./bin/crawler-shell --json status

# 读取用户在网页上划词或点击锁定的当前焦点位置
./bin/crawler-shell --json focus

# 创建或幂等更新话题集合
./bin/crawler-shell --json collection create \
  --id "math-fourier-world" \
  --title "傅里叶分析与频域直觉" \
  --topic "mathematics" \
  --summary "从旋转圆周到连续频谱的逐层推导与交互实验"

# 添加带 Markdown + KaTeX 公式的概念卡片（可通过 --parent 挂载为任意层级的子目录项）
./bin/crawler-shell --json card add-note \
  --collection "math-fourier-world" \
  --id "euler-note" \
  --title "欧拉公式的旋转几何" \
  --question "为什么虚数指数对应匀速圆周运动？" \
  --markdown-file /tmp/euler.md

# 收纳交互式 HTML / Canvas 子页面（界面默认收拢为轻量卡片，按需展开）
./bin/crawler-shell --json card add-frame \
  --collection "math-fourier-world" \
  --id "epicycle-stage" \
  --parent "euler-note" \
  --title "本轮谐波叠加实验" \
  --html-file /tmp/epicycle.html \
  --notes "显示在折叠画布下方的推导说明..."

# 提交结构化幻灯片 JSON 或一键导入已渲染的讲解视频工程目录
./bin/crawler-shell --json card add-deck \
  --collection "math-fourier-world" \
  --id "fourier-deck" \
  --title "四步走通频域变换" \
  --slides-file /tmp/deck.json \
  --video /tmp/lecture.mp4

./bin/crawler-shell --json lecture import /path/to/lectures/my-video-topic
```
