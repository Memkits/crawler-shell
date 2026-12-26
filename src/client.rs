use std::path::Path;
use std::time::Duration;

use reqwest::blocking::Client;
use serde::de::DeserializeOwned;

use crate::model::{
    AttachVideoReq, CardAssociationsDto, CardDto, CardTreeNodeDto, CollectionDto, CreateCardReq,
    CreateCollectionReq, HealthDto, LinkCardReq, RelatedMatchDto, SetUiFocusReq, TogglePinReq,
    UiFocusDto, UpdateCollectionStatusReq, WorkspaceSnapshotDto,
};
use crate::seed;
use crate::store::{DataLayout, Store};

pub enum BackendClient {
    Remote {
        base_url: String,
        http: Client,
        layout: DataLayout,
    },
    Embedded {
        store: Store,
    },
}

impl BackendClient {
    pub fn connect(server_url: &str, explicit_data_dir: Option<&Path>) -> Result<Self, String> {
        let base_url = server_url.trim_end_matches('/').to_owned();
        if let Ok(probe_client) = Client::builder()
            .connect_timeout(Duration::from_millis(150))
            .timeout(Duration::from_secs(10))
            .no_proxy()
            .build()
        {
            let health_url = format!("{base_url}/api/health");
            if let Ok(resp) = probe_client.get(&health_url).send()
                && resp.status().is_success()
                && let Ok(health) = resp.json::<HealthDto>()
            {
                let server_data_path = Path::new(&health.data_dir);
                let layout =
                    DataLayout::resolve(Some(explicit_data_dir.unwrap_or(server_data_path)))?;
                return Ok(Self::Remote {
                    base_url,
                    http: probe_client,
                    layout,
                });
            }
        }

        let layout = DataLayout::resolve(explicit_data_dir)?;
        let store = Store::open(layout)?;
        Ok(Self::Embedded { store })
    }

    pub fn mode_label(&self) -> &'static str {
        match self {
            Self::Remote { .. } => "remote-http (live server)",
            Self::Embedded { .. } => "embedded-redb (offline direct)",
        }
    }

    pub fn layout(&self) -> &DataLayout {
        match self {
            Self::Remote { layout, .. } => layout,
            Self::Embedded { store } => &store.layout,
        }
    }

    pub fn health(&self) -> Result<HealthDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.get(format!("{base_url}/api/health")).send())
            }
            Self::Embedded { store } => store.health(),
        }
    }

    pub fn workspace(&self) -> Result<WorkspaceSnapshotDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.get(format!("{base_url}/api/workspace")).send())
            }
            Self::Embedded { store } => store.workspace_snapshot(),
        }
    }

    pub fn seed_demo(&self) -> Result<WorkspaceSnapshotDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.post(format!("{base_url}/api/seed-demo")).send())
            }
            Self::Embedded { store } => {
                seed::seed_demo_workspace(store)?;
                store.workspace_snapshot()
            }
        }
    }

    pub fn list_collections(&self) -> Result<Vec<CollectionDto>, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.get(format!("{base_url}/api/collections")).send())
            }
            Self::Embedded { store } => store.list_collections(),
        }
    }

    pub fn create_collection(&self, req: CreateCollectionReq) -> Result<CollectionDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.post(format!("{base_url}/api/collections"))
                    .json(&req)
                    .send(),
            ),
            Self::Embedded { store } => store.create_collection(req),
        }
    }

    pub fn update_collection_status(
        &self,
        id: &str,
        status: &str,
    ) -> Result<CollectionDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.patch(format!("{base_url}/api/collections/{id}/status"))
                    .json(&UpdateCollectionStatusReq {
                        status: status.to_owned(),
                    })
                    .send(),
            ),
            Self::Embedded { store } => store.update_collection_status(id, status),
        }
    }

    pub fn delete_collection(&self, id: &str) -> Result<(), String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                let _: serde_json::Value = parse_resp(
                    http.delete(format!("{base_url}/api/collections/{id}"))
                        .send(),
                )?;
                Ok(())
            }
            Self::Embedded { store } => store.delete_collection(id),
        }
    }

    pub fn list_cards(
        &self,
        collection_id: Option<&str>,
        kind: Option<&str>,
        parent_id: Option<&str>,
    ) -> Result<Vec<CardDto>, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                let mut req = http.get(format!("{base_url}/api/cards"));
                if let Some(cid) = collection_id {
                    req = req.query(&[("collection_id", cid)]);
                }
                if let Some(k) = kind {
                    req = req.query(&[("kind", k)]);
                }
                if let Some(p) = parent_id {
                    req = req.query(&[("parent_id", p)]);
                }
                parse_resp(req.send())
            }
            Self::Embedded { store } => store.list_cards(collection_id, kind, parent_id),
        }
    }

    pub fn card_tree(&self, collection_id: Option<&str>) -> Result<Vec<CardTreeNodeDto>, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                let mut req = http.get(format!("{base_url}/api/cards/tree"));
                if let Some(cid) = collection_id {
                    req = req.query(&[("collection_id", cid)]);
                }
                parse_resp(req.send())
            }
            Self::Embedded { store } => store.card_tree(collection_id),
        }
    }

    pub fn get_card(&self, id: &str) -> Result<CardDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.get(format!("{base_url}/api/cards/{id}")).send())
            }
            Self::Embedded { store } => store.get_card(id),
        }
    }

    pub fn create_card(&self, req: CreateCardReq) -> Result<CardDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.post(format!("{base_url}/api/cards"))
                    .json(&req)
                    .send(),
            ),
            Self::Embedded { store } => store.create_card(req),
        }
    }

    pub fn link_card(&self, id: &str, req: LinkCardReq) -> Result<CardDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.patch(format!("{base_url}/api/cards/{id}/link"))
                    .json(&req)
                    .send(),
            ),
            Self::Embedded { store } => store.link_card(id, req),
        }
    }

    pub fn attach_video(&self, id: &str, req: AttachVideoReq) -> Result<CardDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.patch(format!("{base_url}/api/cards/{id}/video"))
                    .json(&req)
                    .send(),
            ),
            Self::Embedded { store } => store.attach_video(id, req),
        }
    }

    pub fn set_card_pinned(&self, id: &str, pinned: bool) -> Result<CardDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.patch(format!("{base_url}/api/cards/{id}/pin"))
                    .json(&TogglePinReq { pinned })
                    .send(),
            ),
            Self::Embedded { store } => store.set_card_pinned(id, pinned),
        }
    }

    pub fn delete_card(&self, id: &str) -> Result<(), String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                let _: serde_json::Value =
                    parse_resp(http.delete(format!("{base_url}/api/cards/{id}")).send())?;
                Ok(())
            }
            Self::Embedded { store } => store.delete_card(id),
        }
    }

    pub fn get_focus(&self) -> Result<UiFocusDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.get(format!("{base_url}/api/focus")).send())
            }
            Self::Embedded { store } => store.layout.read_focus(),
        }
    }

    pub fn set_focus(&self, req: SetUiFocusReq) -> Result<UiFocusDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.post(format!("{base_url}/api/focus"))
                    .json(&req)
                    .send(),
            ),
            Self::Embedded { store } => store.layout.write_focus(req),
        }
    }

    pub fn clear_focus(&self) -> Result<UiFocusDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                parse_resp(http.delete(format!("{base_url}/api/focus")).send())
            }
            Self::Embedded { store } => store.layout.clear_focus(),
        }
    }

    pub fn card_associations(
        &self,
        id: &str,
        limit: usize,
    ) -> Result<CardAssociationsDto, String> {
        match self {
            Self::Remote { base_url, http, .. } => parse_resp(
                http.get(format!("{base_url}/api/cards/{id}/related"))
                    .query(&[("limit", limit.to_string())])
                    .send(),
            ),
            Self::Embedded { store } => store.card_associations(id, limit),
        }
    }

    pub fn search_cards(
        &self,
        query: &str,
        collection_id: Option<&str>,
        only_news: bool,
        date_key: Option<&str>,
        limit: usize,
    ) -> Result<Vec<RelatedMatchDto>, String> {
        match self {
            Self::Remote { base_url, http, .. } => {
                let mut req = http.get(format!("{base_url}/api/search")).query(&[
                    ("q", query),
                    ("only_news", if only_news { "true" } else { "false" }),
                ]);
                if let Some(cid) = collection_id {
                    req = req.query(&[("collection_id", cid)]);
                }
                if let Some(dk) = date_key {
                    req = req.query(&[("date", dk)]);
                }
                req = req.query(&[("limit", limit.to_string())]);
                parse_resp(req.send())
            }
            Self::Embedded { store } => {
                store.search_cards(query, collection_id, only_news, date_key, limit)
            }
        }
    }
}

fn parse_resp<T: DeserializeOwned>(
    res: Result<reqwest::blocking::Response, reqwest::Error>,
) -> Result<T, String> {
    let resp = res.map_err(|e| format!("HTTP transport error: {e}"))?;
    let status = resp.status();
    let body = resp
        .text()
        .map_err(|e| format!("failed reading HTTP body: {e}"))?;
    if !status.is_success() {
        return Err(format!("HTTP {status}: {body}"));
    }
    serde_json::from_str::<T>(&body).map_err(|e| format!("JSON decode error: {e} (body: {body})"))
}
