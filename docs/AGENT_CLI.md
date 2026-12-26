# Crawler Shell — Agent CLI & Local Storage Reference

`crawler-shell` 提供统一的命令行工具 `./bin/crawler-shell`，供各类信息收集与媒介生成 Agent 将图文笔记、图片、视频及交互式 HTML/Canvas 子页面结构化写入本地 UnionID 数据库，并实时同步到浏览器工作台。

- 集合规划与卡片选型规范见：[`docs/CURATION_SPEC.md`](CURATION_SPEC.md)
- 结构化幻灯片 JSON 与合成视频流水线规范见：[`docs/SLIDES_VIDEO_SPEC.md`](SLIDES_VIDEO_SPEC.md)
- HTML / Canvas 交互子页面对接规范见：[`docs/CANVAS_MEDIA_SPEC.md`](CANVAS_MEDIA_SPEC.md)

---

## 1. 存储边界与 Git 隐私隔离

所有业务运行时数据严格保存在 `.local-data/`（可通过 `--data-dir` 或环境变量 `CRAWLER_SHELL_DATA_DIR` 覆盖），已被 `.gitignore` 完整排除：

```text
.local-data/
├── db/
│   └── crawler.redb          # UnionID 本地持久化 ADT 数据库
├── media/
│   └── <id>-<filename>       # 摄入的图片与视频（通过 /local-media/* 流式托管，支持 HTTP 206 Range）
└── frames/
    └── <frame-slug>/         # 摄入的 HTML/Canvas 子页面目录（通过 /local-frames/<slug>/* 同源挂载）
        └── index.html
```

- **绝不**把业务文本、`.redb`、媒体文件或生成的 `.html` 页面放进 Git 跟踪目录。
- 传入 `--file`、`--html-file` 或 `--dir` 时，CLI 会自动将外部临时文件（如 `/tmp/...`）复制到 `.local-data/` 内部。

---

## 2. 双模执行与页面自动刷新机制

`unionid` 基于 `redb` 单写者进程文件锁。为支持后台服务运行期间由多个 Agent 高频调用 CLI 写入：

1. CLI 启动时以 `150ms` 超时探测 `http://127.0.0.1:4310/api/health`（可通过 `--server-url` 或 `CRAWLER_SHELL_SERVER_URL` 指定）。
2. **服务在线（`remote-http` 模式）**：CLI 将媒体/HTML 资产拷入服务端报告的 `data_dir`，随后通过 HTTP API 提交元数据；服务端原子更新数据库、递增 `revision` 并通过 **SSE（`GET /api/events`）** 实时推送给前端页面（同时辅以 2 秒一次的 `GET /api/revision` 版本比对兜底），浏览器无需手动刷新即可自动呈现最新卡片，且已有 `<iframe>` / `<video>` 状态通过 Keyed VDOM 保活不重载。
3. **服务离线（`embedded-redb` 模式）**：CLI 在当前进程内直连 `.local-data/db/crawler.redb` 完成迁移校验与事务提交，退出即释放锁。

---

## 3. 命令速查手册

所有命令均可加全局 `--json` 参数获取格式化 JSON 输出（强烈建议 Agent 始终加 `--json`）。

### 3.1 服务与状态诊断

```bash
CLI="./bin/crawler-shell"

# 查看连接模式（remote-http / embedded-redb）、数据目录、Schema 版本与各模态卡片统计
"$CLI" --json status

# 启动后台服务（默认 127.0.0.1:4310）
"$CLI" serve --seed-if-empty

# 注入演示集合与交互式 Canvas 子页面到 .local-data/
"$CLI" --json seed-demo
```

### 3.2 集合管理（`collection`）

```bash
# 列出所有集合（按 pinned -> active -> archived 及更新时间排序）
"$CLI" --json collection list

# 创建或按 --id 幂等更新集合
"$CLI" --json collection create \
  --id "topic-slug" \
  --title "专题标题" \
  --topic "visual-canvas" \
  --summary "专题简介" \
  --tags "canvas,video,ai" \
  --status "active"        # pinned | active | archived

# 切换集合状态
"$CLI" --json collection status "topic-slug" pinned
"$CLI" --json collection status "topic-slug" archived

# 删除集合及其下属全部卡片
"$CLI" --json collection delete "topic-slug"
```

### 3.3 多模态知识树卡片管理（`card`）

先查看现有知识树大纲（强烈推荐）：

```bash
"$CLI" card tree --collection "topic-slug"
"$CLI" --json card tree --collection "topic-slug"
```

所有 `card add-*` 子命令均支持通用层次与教学元数据参数：
- `--collection <col-id>`（必填，目标集合 ID）
- `--title <text>`（必填，卡片标题）
- `--id <card-slug>`（可选，**强烈推荐指定稳定语义 ID**；相同 `--id` 再次调用即原地 `upsert` 覆盖更新）
- `--parent <parent-card-id>`（可选，挂载到指定父概念卡之下形成逐层深潜树；不传则为顶层起点概念）
- `--related id1,id2`（可选，双向关联其他分支或跨集合的相关概念卡 ID）
- `--question "为什么..."`（可选，核心好奇心追问，显示在父节点的下钻门户卡片与当前卡片顶部）
- `--notes "..."` 或 `--notes-file <path>`（可选，伴随概念推导与直觉说明——可附加在 `frame` / `image` / `video` 卡片下方，实现“交互实验 + 数学推导”一体化！）
- `--order <int>`（默认 `0`，控制同层兄弟节点的排列先后，如 `10`, `20`, `30`）
- `--agent <role-name>`（默认 `agent`，标记产出该卡片的 Agent 名称）
- `--tags a,b,c`（逗号分隔标签）
- `--pinned`（置顶该卡片）

无需重传文件即可调整已有卡片的父子挂载、跨分支关联或追问说明（`card link`）：

```bash
"$CLI" --json card link "child-card-id" \
  --parent "new-parent-id" \
  --add-related "cross-card-1,cross-card-2" \
  --question "更新后的核心追问？" \
  --order 20

# 查询任意卡片的关联邻域（显式双向关联 + 焦点子卡片 + 同标签跨期/跨专题共鸣卡片）
"$CLI" --json card related "child-card-id" --limit 10
```

#### (1) 笔记卡片（`add-note`）

```bash
"$CLI" --json card add-note \
  --collection "topic-slug" \
  --id "summary-v1" \
  --title "调研核心要点" \
  --markdown-file "/tmp/note.md" \
  --agent "research-agent" \
  --tags "summary,notes"
# 也可直接传 --markdown "文本内容..."
```

#### (2) HTML / Canvas / 视频交互子页面卡片（`add-frame`）

三选一提供内容源：`--dir <folder>`（多文件目录，配合 `--entry index.html`）、`--html-file <file.html>`（单文件）、或 `--inline-html '<html...>'`：

```bash
# 多文件子应用目录（推荐复杂 Canvas / 交互分镜使用）
"$CLI" --json card add-frame \
  --collection "topic-slug" \
  --id "motion-stage-v1" \
  --title "交互分镜演示台" \
  --dir "/tmp/motion-stage" \
  --entry "index.html" \
  --height 460 \
  --summary "支持时间轴拖拽与全屏参数面板检视" \
  --agent "canvas-director" \
  --tags "canvas,timeline,interactive" \
  --pinned
```

#### (3) 图片卡片（`add-image`）

```bash
"$CLI" --json card add-image \
  --collection "topic-slug" \
  --id "arch-diagram-v1" \
  --title "流水线拓扑图" \
  --file "/tmp/diagram.png" \
  --caption "图片底部说明文字" \
  --alt "无障碍替代文本" \
  --agent "image-agent" \
  --tags "diagram"
```

#### (4) 结构化幻灯片讲义与合成视频联动卡片（`add-deck` + `attach-video`）

无需编写 HTML，传入符合 [`docs/SLIDES_VIDEO_SPEC.md`](SLIDES_VIDEO_SPEC.md) 的 JSON 文件即可由工作台原生渲染幻灯片，并支持同步或异步追加合成视频：

```bash
# 先提交结构化幻灯片 JSON（也可同时传 --video /tmp/out.mp4）
"$CLI" --json card add-deck \
  --collection "topic-slug" \
  --id "lecture-deck-v1" \
  --parent "root-card-id" \
  --title "4 步核心机制总结讲义" \
  --question "核心追问？" \
  --slides-file "/tmp/deck.json" \
  --agent "lecture-agent" \
  --tags "slides,video"

# 视频合成完毕后原地挂载（自动转码 H.264 yuv420p + faststart 并自动抽帧封面）
"$CLI" --json card attach-video "lecture-deck-v1" \
  --file "/tmp/synthesized.mp4"
```

#### (5) 独立视频卡片（`add-video`）

自动通过 `ffmpeg` 规范化为全浏览器兼容的 `H.264 yuv420p + faststart` `.mp4`（或保留原生 `.webm`），未传 `--poster` 时自动抽帧生成 PNG 封面：

```bash
"$CLI" --json card add-video \
  --collection "topic-slug" \
  --id "render-clip-v1" \
  --title "粒子演化渲染片段" \
  --file "/tmp/clip.mp4" \
  --caption "1080p 渲染输出，支持 HTTP 206 Range 秒级拖动" \
  --agent "video-agent" \
  --tags "video,render"
# 若本地视频已是浏览器可直接播放的 H.264 MP4 且体积较大，可加 --link 采用零拷贝符号链接挂载
```

#### (5) 外部溯源链接卡片（`add-link`）

```bash
"$CLI" --json card add-link \
  --collection "topic-slug" \
  --id "ref-paper" \
  --title "原始论文 / 消息出处" \
  --url "https://example.com/article" \
  --excerpt "关键段落摘录或上下文说明" \
  --agent "collector-agent" \
  --tags "source,reference"
```

#### (6) 查询、置顶与删除

```bash
"$CLI" --json card list --collection "topic-slug"
"$CLI" --json card list --kind frame
"$CLI" --json card get "motion-stage-v1"
"$CLI" --json card pin "motion-stage-v1"
"$CLI" --json card pin "motion-stage-v1" --unpin
"$CLI" --json card delete "old-card-id"
```

### 3.4 讲解视频工程目录一键转图文阅读页（`lecture`）

当本地讲解视频工程目录渲染完成后，可直接用 `lecture import` 将整个目录导入为**图文阅读页 + 视频时间戳联动卡片**：

```bash
# 预览指定工作区下可导入的所有已渲染视频项目（也可设置环境变量 CRAWLER_SHELL_LECTURES_DIR）
"$CLI" lecture scan "/path/to/lectures"

# 将单个视频项目导入为图文阅读页（同 slug 重复执行为原地幂等更新）
"$CLI" --json lecture import "/path/to/lectures/my-topic"
# 可选参数：
#   --collection <col-id>       指定目标集合（省略则按主题关键词自动归入并创建对应讲堂集合）
#   --parent <parent-card-id>   挂载到知识树中某个父卡片之下作为子目录项
#   --id <card-slug>            自定义卡片 ID（多集目录会自动创建系列父卡 + <id>-ep01..N 子卡）
#   --granularity beat|scene    分节粒度：beat（默认，每小节一张定格插图+正文）或 scene（按幕合并）
#   --copy-video                物理复制/重封装视频到 .local-data/media/（默认采用零拷贝符号链接）
#   --refresh-frames            强制重新抽取所有幻灯片关键帧 JPG
#   --omit-companion-notes      不在讲义卡片底部内联拼接配套 .md 全文（适合将长篇手册另行按章节拆为子卡片时使用）

# 批量导入目录下所有已渲染视频项目并自动为 <prefix>-master / <prefix>-ep01..N 建立系列层级关联
"$CLI" --json lecture import-all "/path/to/lectures"
```

### 3.5 每日新闻简报频道、按日归档与焦点关联深挖（`news`）

面向每日定时抓取或按需调研新闻的 Agent，提供从**频道注册 → 按日期刊 → 精短条目拆解 → 焦点二次搜索子卡 → 跨库关联查询**的完整子命令组：

```bash
# 1. 注册（或幂等更新）新闻分类频道，以及查看所有已注册频道
"$CLI" --json news channel register \
  --id "news-pl" \
  --title "编程语言与运行时简报" \
  --topic "programming-languages" \
  --summary "每日追踪编译器、类型系统与运行时关键动态" \
  --tags "compiler,type-system,runtime" \
  --pinned
"$CLI" --json news channel list

# 2. （可选）显式更新当日简报导语；若省略，下一步 news item add 也会自动按日期创建期刊根节点
"$CLI" --json news digest upsert \
  --channel "news-pl" \
  --date "2026-12-27" \
  --summary "今日焦点概览..."
"$CLI" --json news digest list --channel "news-pl"

# 3. 检索库内已有的相关历史新闻或深度知识专题卡片，获取可关联的 card_id
"$CLI" --json news search "compiler async" --limit 8

# 4. 在指定频道与日期下添加精短新闻条目卡（--takeaway 在简报时间线直接展示，--url 附原文出处）
"$CLI" --json news item add \
  --channel "news-pl" \
  --date "2026-12-27" \
  --id "news-pl-20261227-topic1" \
  --order 10 \
  --title "新闻条目标题" \
  --takeaway "1~2 句核心看点：发生了什么、核心价值是什么" \
  --url "https://example.com/announcement" \
  --markdown-file "/tmp/item-background.md" \
  --related "existing-topic-card-id" \
  --tags "compiler,async"

# 5. 针对该新闻中的某个关键技术点二次搜索后，集中挂载为该条目的焦点深挖子卡
"$CLI" --json news expand \
  --item "news-pl-20261227-topic1" \
  --id "news-pl-20261227-topic1-point1" \
  --point "焦点深挖：该特性的底层机制与历史背景" \
  --takeaway "一句话浓缩二次检索结论" \
  --url "https://example.com/deep-dive-ref" \
  --markdown-file "/tmp/point-synthesis.md" \
  --related "another-related-card-id" \
  --tags "compiler,abi"

# 6. 单文件声明式批量导入（一次性幂等写入频道、日期导语、多条简讯及其嵌套焦点子卡）
"$CLI" --json news import --file "/tmp/daily-briefing.json"
```

`news import --file` 支持单个简报对象、`[...]` 数组或 `{"briefings": [...]}` 包装格式，结构如下（正文 `markdown` 中可直接书写 `[《关联卡片》](card:<card-id>)` 内联双向跳转链接）：

```json
{
  "briefings": [
    {
      "channel": {
        "id": "news-pl",
        "title": "编程语言与运行时简报",
        "topic": "programming-languages",
        "summary": "每日追踪关键版本与编译器进展",
        "tags": ["compiler", "runtime"],
        "pinned": true
      },
      "date": "2026-12-27",
      "digest_summary": "今日核心看点概览",
      "agent": "daily-news-agent",
      "items": [
        {
          "id": "news-pl-20261227-topic1",
          "title": "简明新闻标题",
          "takeaway": "1~2 句精炼核心看点",
          "url": "https://example.com/announcement",
          "tags": ["compiler", "async"],
          "related": ["existing-topic-card-id"],
          "markdown": "- 背景拆解，并支持内联卡片跳转 `[《关联专题》](card:existing-topic-card-id)`。",
          "expansions": [
            {
              "id": "news-pl-20261227-topic1-point1",
              "point": "焦点深挖：关键概念的底层机制",
              "takeaway": "针对该焦点的浓缩结论",
              "tags": ["compiler", "abi"],
              "related": ["another-related-card-id"],
              "markdown": "围绕该焦点二次联网检索整理的结构化说明..."
            }
          ]
        }
      ]
    }
  ]
}
```

### 3.6 读取用户在网页上划词 / 点击锁定的当前靶点（`focus`）

用户在浏览器工作台中执行以下任一操作时，前端都会实时将精确坐标同步至 `.local-data/focus.json`（同时支持一键复制结构化提示词到剪贴板）：
1. **鼠标划词选中任意文字**（自动弹出悬浮工具条：`📋 复制选区定位给 AI` / `🔍 就此深潜子卡` / `🛠 修改此处`）；
2. **`Option(Alt) + 点击` 任意段落、公式、表格行或分镜**（一步完成高亮闪烁、复制定位到剪贴板并同步 `focus`）；
3. **点击卡片顶部、图文小节、Canvas 画布或讲义区的 `🎯 引用...` 按钮**；
4. **Canvas 子页面内通过 `postMessage({ type: "crawler-shell:context", cardId, label, selectedText })` 上报当前交互参数**。

因此，当用户在对话框中直接说“处理我刚在界面上选中的那个位置”时，Agent 只需运行：

```bash
# 获取结构化 JSON（含 collection_id, card_id, zone, slide_index, start_sec, selected_text, user_note）
"$CLI" --json focus

# 输出人类与 LLM 可读的标准定位提示词块
"$CLI" focus prompt

# 清空当前界面焦点
"$CLI" focus clear
```

---

## 4. HTTP REST 与实时推送接口一览

| Method & Path | 说明 |
| --- | --- |
| `GET /api/health` | 服务健康状态、UnionID Schema hash 与当前 `data_dir` |
| `GET /api/revision` | 轻量单调数据版本号（`{"revision": ...}`，含内存变更计数与 `redb` 文件时间戳） |
| `GET /api/events` | SSE（`text/event-stream`）实时推送 `event: revision`，驱动网页毫秒级同步 |
| `GET / POST / DELETE /api/focus` | 读取 / 更新 / 清空用户在网页上划词或点击锁定的当前焦点位置（对应 CLI `crawler-shell focus`） |
| `GET /api/workspace` | 完整工作台快照（`revision`, `collections`, `cards`, `stats`, `data_dir`） |
| `POST /api/seed-demo` | 在 `.local-data/` 生成示例集合与交互式 Canvas 子页面 |
| `GET / POST /api/collections` | 查询集合列表 / 创建或幂等更新集合 |
| `PATCH /api/collections/{id}/status` | 更新集合状态（`{"status": "pinned"}`） |
| `DELETE /api/collections/{id}` | 删除集合及其卡片 |
| `GET / POST /api/cards` | 按 `?collection_id=&kind=` 查询卡片 / 创建或幂等更新卡片 |
| `GET / DELETE /api/cards/{id}` | 获取单卡详情 / 删除卡片 |
| `GET /api/cards/{id}/related` | 获取卡片关联邻域（显式双向关联、直接焦点子卡片、同标签跨期/跨专题共鸣卡片） |
| `GET /api/search?q=...` | 全局关联检索（支持 `collection_id`、`only_news`、`date`、`limit` 参数） |
| `PATCH /api/cards/{id}/pin` | 置顶或取消置顶（`{"pinned": true}`） |
| `GET /local-media/{*path}` | 托管 `.local-data/media/` 媒体资源（支持 HTTP Range `206`） |
| `GET /local-frames/{*path}` | 托管 `.local-data/frames/` 子网页资源（供受控 `<iframe>` 加载，注入 `?mode=card\|fullscreen\|standalone`） |
