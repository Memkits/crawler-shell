# AGENTS.md — Crawler Shell 协作与接入总引

欢迎进入 `crawler-shell` 仓库。参与本项目的 AI Agent 分为**两种截然不同的职责角色**，请在动手前先确认你的任务属于哪一类：

| 你的任务类型 | 适用角色 | 允许的操作范围 | 首选阅读文档 |
| --- | --- | --- | --- |
| **收集消息、整理笔记、制作图片/视频/HTML Canvas 交互媒介并写入工作台**（绝大多数场景） | **角色 A：内容投递与媒介生成 Agent（默认）** | **仅通过 `./bin/crawler-shell` CLI 写入数据**；临时构建文件放 `/tmp` 或 Agent 自身 scratch 目录 | 本文件第 1 节 + [`docs/CURATION_SPEC.md`](docs/CURATION_SPEC.md) + [`docs/CANVAS_MEDIA_SPEC.md`](docs/CANVAS_MEDIA_SPEC.md) + [`docs/AGENT_CLI.md`](docs/AGENT_CLI.md) |
| **修改 `crawler-shell` 本身的网页界面、后端接口、CLI 功能或数据库 Schema** | **角色 B：工作台研发维护 Agent** | 修改 `calcit.cirru`、`src/*.rs`、`db/*.unid` 并保证热更新与静态检查通过 | 本文件第 2 节 |

> [!IMPORTANT]
> **公共 GitHub 数据隔离红线（所有角色必须遵守）**
> 本 Git 仓库仅用于存放 `crawler-shell` 平台自身的源代码与空 Schema 定义，会推送到公共 GitHub。
> **严禁**将任何抓取来的消息文本、数据库 `.redb`、图片、视频，或为具体内容制作的 `.html` / Canvas 页面直接写入本仓库的 Git 跟踪目录！所有业务数据与媒介资产必须通过 `./bin/crawler-shell` 摄入（自动落盘到已 gitignore 的 `.local-data/`）。

---

## 1. 角色 A 指引：内容投递与媒介生成 Agent（默认角色）

如果你正在替用户收集信息、归纳调研结论，或者生成图表、视频、交互式 HTML/Canvas 分镜与可视化页面：

- **不要修改**本仓库中的 `calcit.cirru`、`src/`、`db/`、`index.html` 等源码文件。
- **直接调用 CLI**：在仓库根目录下调用 `./bin/crawler-shell`（建议统一加 `--json` 获取结构化输出）。
- **秒取用户在网页上选中/点击的位置（`focus`）**：当用户说“看我刚在界面上选中的地方”、“把我点的那一节展开一下”而未粘贴具体卡片 ID 时，**第一时间执行 `./bin/crawler-shell --json focus`**（或 `./bin/crawler-shell focus`），即可直接读取用户在网页上通过划词、`Option+点击` 或「引用」按钮锁定的精确 `collection_id`、`card_id`、分镜小节 `slide_index`、视频秒数 `start_sec` 与 `selected_text`！
- **页面自动同步**：只要后台服务在线，每次 CLI 写入都会触发服务端 `revision` 递增并通过 SSE（`/api/events`）+ 版本号轮询在毫秒级自动刷新用户浏览器页面，无需手动刷新或重启任何进程；即使服务未启动，CLI 也会自动回退为直写本地 `.local-data/db/crawler.redb`。

### 1.1 文档导航（按需查阅）

1. **怎么规划集合、每日新闻简报频道与层次化知识树？** → [`docs/CURATION_SPEC.md`](docs/CURATION_SPEC.md)
   - 长期专题集合（`kind="topic"`）与预注册每日新闻简报频道（`kind="news"`）双轨规范；按日期期刊挂靠简短新闻条目、针对条目内焦点二次搜索扩展子卡片（`news expand`）与跨期/跨专题关联检索（`news search` / `card related`）。
2. **怎么提交结构化幻灯片（无需写 HTML）、挂载合成视频，或把讲解视频工程一键转为可阅读图文页？** → [`docs/SLIDES_VIDEO_SPEC.md`](docs/SLIDES_VIDEO_SPEC.md)
   - `lecture import <dir>` 一键抽取讲解视频关键帧插图、时间轴讲稿与配套 Markdown 手册生成图文阅读页；以及通用 `deck.json`、`card add-deck` → `card attach-video` 两阶段联动流水线。
3. **怎么编写能与工作台完美对接的 HTML / Canvas 交互子页面？** → [`docs/CANVAS_MEDIA_SPEC.md`](docs/CANVAS_MEDIA_SPEC.md)
   - 单文件 vs 多文件目录（`--dir`）规范、同源复用 `/local-media/*` 大视频/音频流、`?mode=card|fullscreen|standalone` 视口自适应协议、`postMessage` 下钻跳转桥接。
4. **CLI 具体参数怎么传？** → [`docs/AGENT_CLI.md`](docs/AGENT_CLI.md) 或激活技能 [`.agents/skills/crawler-shell/SKILL.md`](.agents/skills/crawler-shell/SKILL.md)

### 1.2 30 秒最小投递闭环

```bash
CLI="./bin/crawler-shell"

# 0. 若用户在网页中已划词或点击锁定了某处内容，可先直接读取当前焦点
"$CLI" --json focus

# 1. 查看现有集合与知识脉络树，优先挂载到已有节点下继续深挖
"$CLI" --json status
"$CLI" --json collection list
"$CLI" card tree --collection "topic-slug"

# 2. 如需开辟新专题，创建带稳定 --id 的集合（同 ID 重复调用为幂等更新）
"$CLI" --json collection create \
  --id "topic-slug" \
  --title "专题标题" \
  --topic "mathematics" \
  --summary "一句话说明该专题的探索主线" \
  --tags "tag1,tag2" \
  --status "active"

# 3. 写入顶层起点概念（不传 --parent 即为第 1 层入口；Canvas 卡片可直接附带 --question 与 --notes！）
"$CLI" --json card add-frame \
  --collection "topic-slug" \
  --id "topic-root-stage" \
  --order 10 \
  --title "顶层起点概念标题" \
  --question "引发好奇心的核心追问：为什么...？" \
  --html-file "/tmp/root-stage.html" \
  --height 430 \
  --summary "画布操作提示" \
  --notes "显示在交互画布下方的直觉解释与推导要点..." \
  --agent "math-curator" \
  --tags "canvas,interactive"

# 4. 在父节点下逐层延伸子知识点（--parent 指向父卡 ID，--related 可跨分支/跨专题双向关联）
"$CLI" --json card add-note \
  --collection "topic-slug" \
  --id "topic-deep-child" \
  --parent "topic-root-stage" \
  --related "other-card-id" \
  --order 10 \
  --title "第二层深潜知识点" \
  --question "从上一层自然生长出的追问：如果...会怎样？" \
  --markdown-file "/tmp/deep-child.md" \
  --agent "math-curator" \
  --tags "derivation"

# 5. 每日新闻抓取与焦点关联深挖（预注册分类频道 -> 按日期归档简讯 -> 焦点二次检索扩展）
"$CLI" --json news channel register \
  --id "news-tech" \
  --title "技术前沿每日简报" \
  --topic "programming-languages" \
  --summary "每日精选关键进展与焦点背景拆解" \
  --tags "compiler,runtime"

"$CLI" --json news item add \
  --channel "news-tech" \
  --date "2026-12-27" \
  --id "news-tech-20261227-item1" \
  --title "简明新闻标题" \
  --takeaway "1~2 句核心速览（直接在简报流展示，无需点进长文即可掌握重点）" \
  --url "https://example.com/post" \
  --markdown-file "/tmp/news-detail.md" \
  --related "topic-root-stage" \
  --tags "compiler"

"$CLI" --json news expand \
  --item "news-tech-20261227-item1" \
  --id "news-tech-20261227-point1" \
  --point "焦点概念深挖：围绕该新闻中的关键术语联网补充背景" \
  --takeaway "针对该焦点的提炼结论" \
  --markdown-file "/tmp/point-search.md" \
  --related "topic-deep-child"

# 也可将整个频道当日简报与嵌套焦点子卡写入单个 JSON，一条命令幂等批量导入：
"$CLI" --json news import --file "/tmp/daily-briefing.json"
```

---

## 2. 角色 B 指引：工作台研发维护 Agent

仅当用户明确要求开发或修改 `crawler-shell` 平台本身时参考本节。

### 2.1 技术栈概览

- **前端（`calcit.cirru`）**：Calcit `0.80.6` + Respo（`respo.calcit`、`respo-ui.calcit`、`reel.calcit`、`js-ffi`）+ Vite `8.x` HMR。
  - Keyed 列表渲染（`respo.core/list->`）保证新增数据刷新时不重置已挂载 `<iframe>` 与 `<video>` 内部状态。
  - 实时同步位于 `app.api/subscribe-live-events!`（SSE `/api/events`）与 `app.api/check-revision!`（2s `/api/revision` 版本比对）。
- **数据库（`db/`）**：声明式 **UnionID**（`0.14.0` / `redb`）代数数据类型 Schema（`CollectionStatus`、`Collection`、`CardPayload`、`Card`）。
- **后端与 CLI（`src/`）**：Rust（`axum` + `tower-http` + `unionid::server::ConcurrentEngine` + `clap`），提供 `/api/*`、`/local-media/*`（支持 HTTP `206 Range`）、`/local-frames/*`（同源子网页目录托管）及双模 CLI。

### 2.2 Calcit Snapshot 编辑与热更新契约

1. 首次修改 `calcit.cirru` 前运行 `calcit docs agents --contract` 并确认 `calcit -v` 与 `deps.cirru` 中的 `:calcit-version` 一致。
2. **禁止**将 `calcit.cirru` 当作普通文本手改或正则替换；必须使用 `calcit query`、`calcit edit`、`calcit tree`、`calcit config` 结构化修改，最后执行 `calcit calcit.cirru edit format`。
3. 前端验证与热更新触发（`calcit edit inc` 已于 `0.53.0` 移除，直接执行 `calcit calcit.cirru js` 输出到 `js-out/` 即可触发运行中的 Vite HMR 自动热更新）：
   ```bash
   caps --strict --ci
   calcit calcit.cirru --check-only --all-defs --include-tests --summary-only
   calcit calcit.cirru test --require-match
   calcit calcit.cirru js
   yarn vite build --base=./
   ```

### 2.3 UnionID 与 Rust 后端维护校验

修改 `db/*.unid` 后需先格式化并通过项目校验；修改 `src/*.rs` 后重新编译并按需重启后台 `crawler-shell serve` 守护进程：

```bash
unionid fmt --write db/schema.unid db/migrations/*.unid db/queries/*.unid
unionid project check --dir db
cargo build
```
