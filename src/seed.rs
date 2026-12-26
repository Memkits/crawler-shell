use crate::model::{CreateCardReq, CreateCollectionReq};
use crate::store::Store;

/// Minimal starter seed when `--seed-if-empty` runs on a brand new empty `.local-data/`.
pub fn seed_demo_workspace(store: &Store) -> Result<(), String> {
    let col = store.create_collection(CreateCollectionReq {
        id: Some("math-fourier-world".into()),
        title: "傅里叶分析：从旋转圆周到频域世界".into(),
        summary: "从圆周旋转直觉出发，逐层深潜欧拉公式、泰勒级数桥梁、函数内积筛子与时频测不准原理。".into(),
        topic: "mathematics".into(),
        tags: vec!["fourier".into(), "complex".into(), "calculus".into()],
        status: Some("pinned".into()),
    })?;

    store.create_card(CreateCardReq {
        id: Some("math-fourier-root".into()),
        collection_id: col.id,
        parent_id: None,
        related_ids: vec![],
        question: Some("为什么任何复杂的周期波形，都能拆解成若干个匀速旋转圆周的叠加？".into()),
        notes: Some("点击下方子知识点即可沿着兴趣脉络层层深入探索。".into()),
        sort_order: Some(10),
        title: "万物皆可拆成旋转的圆：傅里叶级数总览".into(),
        source_agent: Some("math-curator".into()),
        tags: vec!["fourier".into(), "epicycles".into()],
        pinned: true,
        kind: "note".into(),
        markdown: Some("傅里叶分析的核心洞见：复杂周期信号在「频率基底」下只是一组互不干扰的匀速圆周运动。".into()),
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
