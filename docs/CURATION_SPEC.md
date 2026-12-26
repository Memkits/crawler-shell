# 知识集合与多模态卡片整理规范（Curation Specification）

本文档面向通过命令行向 `crawler-shell` 投递内容的 AI Agent，约定如何将零散的消息流、调研结论、图片、视频以及交互式 HTML/Canvas 媒介组织成高信噪比、可持续演进的知识集合。

---

## 1. 核心设计原则

1. **集合（Collection）按“主题 / 长期任务”聚合，不按单次对话新建**
   - 每次投递前先运行 `./bin/crawler-shell --json collection list`。
   - 如果已有同主题集合（例如 `daily-tech-radar` 或某个专项研究集合），直接往该集合追加或更新卡片。
   - 新建集合时显式传入语义化 `--id`（kebab-case，如 `rust-wasi-ecosystem`、`video-motion-experiments`）。
2. **卡片（Card）是“加工后的成品单元”，不是原始聊天记录垃圾桶**
   - 不要把未经提炼的超长终端日志或杂乱对话直接塞进单张 `note`。
   - 将复杂产出拆解为**互相配合的一组异构卡片**（见第 4 节组合范式）。
3. **用稳定 `--id` 实现“原地进化（Upsert）”，避免重复废卡**
   - `collection create` 与所有 `card add-*` 命令均支持 `--id <slug>`，底层基于 UnionID `upsert` 按主键原子覆盖。
   - 当用户要求“把刚才那张图解改清晰一点”或“补充今天的新进展到总结卡”时，**传入相同的 `--id` 重新执行命令**即可原地更新，网页端会立即无感刷新。

---

## 2. 集合（Collection）字段规范

| 参数 | 规范说明 | 示例 |
| --- | --- | --- |
| `--id` | 小写字母 + 数字 + 连字符（`a-z0-9-`），长度建议 `8~36` 字符，代表稳定业务标识 | `webgpu-fluid-study` |
| `--title` | 简洁直观的中文或双语标题（建议 `6~20` 字） | `"WebGPU 流体与粒子实验"` |
| `--topic` | 一级领域分类词（用于徽章展示与归类），推荐枚举见下 | `visual-canvas` |
| `--summary` | 1~2 句话说明该集合边界与收录标准 | `"收录流体渲染推导笔记、录制视频与可交互 Canvas 沙盒。"` |
| `--tags` | 2~5 个逗号分隔的小写标签 | `webgpu,fluid,canvas` |
| `--status` | `pinned`（核心长期置顶）\| `active`（默认活跃）\| `archived`（完结归档） | `active` |

推荐 `--topic` 分类词：
- `research`：技术调研、论文解读、深度对比
- `news`：日常消息收集、动态追踪、情报简报
- `visual-canvas`：交互式图形、数据可视化、Canvas/SVG 实验
- `media-video`：视频分镜、动效演示、音视频生成产物
- `task-report`：工程任务复盘、架构方案、基准测试报告

---

## 3. 六类卡片（Card Modality）选型决策矩阵

| 形态 (`kind`) | CLI 子命令 | 适用场景 | 不适用 / 替代建议 |
| --- | --- | --- | --- |
| **幻灯片讲义 + 合成视频 (`deck`)** | `card add-deck` (+ `card attach-video`) | **AI 总结的分步幻灯片讲义（无需写 HTML，直接传 JSON），以及由幻灯片进一步合成的讲解视频（支持按 `start_sec` 点击页码跳视频章节）** | 需要自由鼠标拖拽物理沙盒或实时参数模拟 → 改用 `frame` |
| **笔记 (`note`)** | `card add-note` | 结构化结论要点、定理证明、对比清单、步骤拆解 | 分幕式教学总结或配音视频台本 → 优先用 `deck` |
| **交互子网页 (`frame`)** | `card add-frame` | **HTML5 Canvas 实时数学实验、参数化模拟器、可拖拽几何画板、自定义 WebGL 可视化** | 普通幻灯片总结不要手写 HTML → 直接用原生 `deck` |
| **合成/独立视频 (`video`)** | `card add-video` | 独立渲染动画、屏幕录制、无幻灯片结构的单段合成视频（自动转码 `H.264 yuv420p + faststart` 并自动抽帧封面，支持 HTTP `206 Range`） | 如果该视频是由幻灯片讲义合成的，直接用 `card add-deck` + `card attach-video` 把讲义与视频合在一张卡片里联动效果更好 |
| **图片 (`image`)** | `card add-image` | AI 生成图片、静态 SVG 架构图、渲染快照、高清对比截图 | 多页序列图解 → 放入 `deck` 每页的 `image_file` |
| **外部链接 (`link`)** | `card add-link` | 原始消息链接、GitHub 仓库、论文地址、参考文档（配 `--excerpt` 说明看点） | 不要只丢一个裸 URL 而不写 `--title` 和 `--excerpt` |

---

## 4. 多层级横向展开与间歇式子目录范式（核心！）

工作台采用**「总览卡片栅格 + 右侧多栏无限横向展开（Stacked Reading Panes）」**设计：
- 未打开卡片时，右侧呈现当前话题的等高入口卡片栅格；
- 点击任一卡片后，在右侧逐栏展开第 1 层、第 2 层……第 N 层阅读白卡；
- **任意中间层级的卡片只要挂载了子节点（`--parent <card-id>`），就会自动在导读下方渲染出规整的「本节下属目录」栅格**，支持“话题入口 → 章节目录 → 正文页 → 子目录页 → 正文/交互实验”按需继续发散。

因此，Agent 在整理知识（尤其是数学、计算机原理、系列视频讲义等深度主题）时请遵循以下规范：

1. **投递前先看树与焦点**：
   - 若用户提到了“界面上刚选中的那一块”，先运行 `./bin/crawler-shell --json focus` 获取精确卡片与小节坐标；
   - 运行 `./bin/crawler-shell card tree --collection <col-id>`，看清当前知识树有哪些层、哪些节点适合扩展为子目录。
2. **用 `--parent <parent-card-id>` 建立父子层级与中间子目录**：
   - 顶层入口卡片（不传 `--parent`）既可以是单篇专题，也可以是某个多集系列或章节的**总目录导览卡**；
   - 随着后续新幻灯片（Slides）或新推导不断补充进来，可以随时以任意已有卡片作为 `--parent` 继续向下挂载子节点，配合 `--order 10,20,30` 控制目录顺序。
3. **携带 `--question` 导读摘要与完整的 Markdown + KaTeX 正文**：
   - 前端原生支持完整 GFM Markdown（标题、表格、代码块、引用）与 KaTeX 数学公式（行内 `$...$`、块级 `$$...$$`，反引号内 `$` 变量自动保护）。
4. **视觉实验折叠伴读（`add-frame` + `--notes`）& 跨树关联（`--related`）**：
   - `frame` 交互画布与配套视频在阅读栏中默认收拢为单行轻量卡片，不会遮挡长文阅读；请直接给 `card add-frame` 传入 `--notes`（或 `--notes-file`），让折叠画布下方紧跟清晰的文字与公式推导！
   - 跨分支或跨话题相关的节点传入 `--related <target-card-id>`，点击后同样会在右侧下一栏平滑展开对照阅读。

---

## 5. 署名与标签约定

- **`--agent <name>`**：请填写真实体现当前职责的短横线标识（如 `news-digest-agent`、`canvas-motion-agent`、`video-producer`、`arch-reviewer`），页面卡片底部会展示来源署名，并支持在顶部搜索框按 Agent 名称过滤。
- **`--tags a,b,c`**：统一使用小写（英文单词或简短中文词），不带 `#` 号（前端渲染时会自动添加 `#` 胶囊样式）。
