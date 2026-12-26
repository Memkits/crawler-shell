use crate::model::{CreateCardReq, CreateCollectionReq};
use crate::store::Store;

/// Minimal generic starter seed when `--seed-if-empty` or `seed-demo` runs on a brand new empty `.local-data/`.
pub fn seed_demo_workspace(store: &Store) -> Result<(), String> {
    let col = store.create_collection(CreateCollectionReq {
        id: Some("getting-started".into()),
        title: "示例专题：多模态知识收集与分层卡片".into(),
        summary: "演示如何通过 crawler-shell CLI 组织图文讲义、视频、交互画布与多层知识树。".into(),
        topic: "general".into(),
        kind: Some("topic".into()),
        tags: vec!["demo".into(), "guide".into()],
        status: Some("active".into()),
    })?;

    store.create_card(CreateCardReq {
        id: Some("getting-started-root".into()),
        collection_id: col.id,
        parent_id: None,
        related_ids: vec![],
        question: Some("如何将 AI 收集的笔记、幻灯片视频与交互子网页按层次整理进工作台？".into()),
        notes: Some("实际业务专题与卡片数据均存储在本地数据库（.local-data/）中，前端在运行时动态读取渲染。".into()),
        sort_order: Some(10),
        date_key: None,
        source_url: None,
        title: "欢迎使用 Crawler Shell 多模态知识工作台".into(),
        source_agent: Some("system-seed".into()),
        tags: vec!["demo".into(), "quickstart".into()],
        pinned: false,
        kind: "note".into(),
        markdown: Some("通过 `./bin/crawler-shell` 命令行即可向本地数据库创建专题集合并追加多层知识卡片，页面会通过 SSE 自动实时刷新。".into()),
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

    Ok(())
}
