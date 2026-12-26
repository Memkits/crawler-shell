use std::convert::Infallible;
use std::net::SocketAddr;
use std::pin::Pin;
use std::sync::Arc;
use std::task::{Context, Poll};
use std::time::Duration;

use axum::extract::{Path as AxumPath, Query, State};
use axum::http::StatusCode;
use axum::response::sse::{Event, KeepAlive, Sse};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, patch, post};
use axum::{Json, Router};
use serde::Deserialize;
use serde_json::json;
use tower_http::cors::{AllowOrigin, Any, CorsLayer};
use tower_http::services::{ServeDir, ServeFile};

use crate::model::{
    AttachVideoReq, CreateCardReq, CreateCollectionReq, LinkCardReq, SetUiFocusReq, TogglePinReq,
    UpdateCollectionStatusReq,
};
use crate::seed;
use crate::store::{Store, resolve_project_root};

#[derive(Clone)]
pub struct AppState {
    pub store: Arc<Store>,
}

#[derive(Debug, Deserialize, Default)]
pub struct CardFilterQuery {
    pub collection_id: Option<String>,
    pub kind: Option<String>,
    pub parent_id: Option<String>,
}

#[derive(Debug, Deserialize, Default)]
pub struct SearchQuery {
    #[serde(default)]
    pub q: String,
    pub collection_id: Option<String>,
    #[serde(default)]
    pub only_news: bool,
    pub date: Option<String>,
    pub limit: Option<usize>,
}

#[derive(Debug, Deserialize, Default)]
pub struct RelatedQuery {
    pub limit: Option<usize>,
}

pub async fn run_server(store: Store, addr: SocketAddr) -> Result<(), String> {
    let media_dir = store.layout.media_dir.clone();
    let frames_dir = store.layout.frames_dir.clone();
    let dist_dir = resolve_project_root().join("dist");

    let state = AppState {
        store: Arc::new(store),
    };

    let cors = CorsLayer::new()
        .allow_origin(AllowOrigin::predicate(|origin, _req_parts| {
            let Ok(s) = origin.to_str() else {
                return false;
            };
            s.starts_with("http://127.0.0.1:")
                || s == "http://127.0.0.1"
                || s.starts_with("http://localhost:")
                || s == "http://localhost"
        }))
        .allow_methods(Any)
        .allow_headers(Any);

    let api = Router::new()
        .route("/health", get(api_health))
        .route("/revision", get(api_revision))
        .route("/events", get(api_events))
        .route("/focus", get(api_get_focus).post(api_set_focus).delete(api_clear_focus))
        .route("/workspace", get(api_workspace))
        .route("/seed-demo", post(api_seed_demo))
        .route("/collections", get(api_list_collections).post(api_create_collection))
        .route("/collections/{id}/status", patch(api_update_collection_status))
        .route("/collections/{id}", delete(api_delete_collection))
        .route("/cards", get(api_list_cards).post(api_create_card))
        .route("/cards/tree", get(api_card_tree))
        .route("/cards/{id}", get(api_get_card).delete(api_delete_card))
        .route("/cards/{id}/related", get(api_card_related))
        .route("/cards/{id}/pin", patch(api_pin_card))
        .route("/cards/{id}/link", patch(api_link_card))
        .route("/cards/{id}/video", patch(api_attach_video))
        .route("/search", get(api_search_cards));

    let mut app = Router::new()
        .nest("/api", api)
        .nest_service("/local-media", ServeDir::new(media_dir))
        .nest_service(
            "/local-frames",
            ServeDir::new(frames_dir).append_index_html_on_directories(true),
        )
        .layer(cors)
        .with_state(state);

    if dist_dir.join("index.html").is_file() {
        let index_file = dist_dir.join("index.html");
        app = app.fallback_service(
            ServeDir::new(dist_dir).not_found_service(ServeFile::new(index_file)),
        );
    }

    let listener = tokio::net::TcpListener::bind(addr)
        .await
        .map_err(|e| format!("failed binding {addr}: {e}"))?;
    println!("crawler-shell server listening on http://{addr}");
    axum::serve(listener, app)
        .await
        .map_err(|e| format!("server error: {e}"))
}

fn err_resp(status: StatusCode, msg: String) -> Response {
    (status, Json(json!({ "ok": false, "error": msg }))).into_response()
}

async fn api_health(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.health()).await {
        Ok(Ok(dto)) => Json(dto).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_revision(State(state): State<AppState>) -> Response {
    Json(state.store.revision_dto()).into_response()
}

async fn api_get_focus(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.layout.read_focus()).await {
        Ok(Ok(dto)) => Json(dto).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_set_focus(
    State(state): State<AppState>,
    Json(req): Json<SetUiFocusReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || {
        let mut enriched = req;
        if (enriched.card_title.is_empty() || enriched.collection_id.is_empty())
            && !enriched.card_id.trim().is_empty()
            && let Ok(card) = store.get_card(&enriched.card_id)
        {
            if enriched.card_title.is_empty() {
                enriched.card_title = card.title;
            }
            if enriched.card_kind.is_empty() {
                enriched.card_kind = card.kind;
            }
            if enriched.collection_id.is_empty() {
                enriched.collection_id = card.collection_id;
            }
        }
        if enriched.collection_title.is_empty()
            && !enriched.collection_id.is_empty()
            && let Ok(cols) = store.list_collections()
            && let Some(col) = cols.into_iter().find(|c| c.id == enriched.collection_id)
        {
            enriched.collection_title = col.title;
        }
        store.layout.write_focus(enriched)
    })
    .await
    {
        Ok(Ok(dto)) => Json(dto).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_clear_focus(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.layout.clear_focus()).await {
        Ok(Ok(dto)) => Json(dto).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_events(State(state): State<AppState>) -> Response {
    let initial = state.store.current_revision();
    let mut bcast_rx = state.store.subscribe_events();
    let (tx, rx) = tokio::sync::mpsc::channel::<i64>(16);
    tokio::spawn(async move {
        let _ = tx.send(initial).await;
        loop {
            match bcast_rx.recv().await {
                Ok(rev) => {
                    if tx.send(rev).await.is_err() {
                        break;
                    }
                }
                Err(tokio::sync::broadcast::error::RecvError::Lagged(_)) => continue,
                Err(tokio::sync::broadcast::error::RecvError::Closed) => break,
            }
        }
    });

    Sse::new(MpscSseStream { rx })
        .keep_alive(KeepAlive::new().interval(Duration::from_secs(15)).text("keepalive"))
        .into_response()
}

struct MpscSseStream {
    rx: tokio::sync::mpsc::Receiver<i64>,
}

impl futures_core::Stream for MpscSseStream {
    type Item = Result<Event, Infallible>;

    fn poll_next(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Option<Self::Item>> {
        match self.rx.poll_recv(cx) {
            Poll::Ready(Some(rev)) => {
                let payload = json!({ "revision": rev }).to_string();
                Poll::Ready(Some(Ok(Event::default().event("revision").data(payload))))
            }
            Poll::Ready(None) => Poll::Ready(None),
            Poll::Pending => Poll::Pending,
        }
    }
}

async fn api_workspace(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.workspace_snapshot()).await {
        Ok(Ok(snapshot)) => Json(snapshot).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_seed_demo(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || {
        seed::seed_demo_workspace(&store)?;
        store.workspace_snapshot()
    })
    .await
    {
        Ok(Ok(snapshot)) => Json(snapshot).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_list_collections(State(state): State<AppState>) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.list_collections()).await {
        Ok(Ok(items)) => Json(items).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_create_collection(
    State(state): State<AppState>,
    Json(req): Json<CreateCollectionReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.create_collection(req)).await {
        Ok(Ok(col)) => (StatusCode::CREATED, Json(col)).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_update_collection_status(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<UpdateCollectionStatusReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.update_collection_status(&id, &req.status))
        .await
    {
        Ok(Ok(col)) => Json(col).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_delete_collection(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Response {
    let store = Arc::clone(&state.store);
    let target_id = id.clone();
    match tokio::task::spawn_blocking(move || store.delete_collection(&target_id)).await {
        Ok(Ok(())) => Json(json!({ "ok": true, "deleted_id": id })).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_list_cards(
    State(state): State<AppState>,
    Query(filter): Query<CardFilterQuery>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || {
        store.list_cards(
            filter.collection_id.as_deref(),
            filter.kind.as_deref(),
            filter.parent_id.as_deref(),
        )
    })
    .await
    {
        Ok(Ok(items)) => Json(items).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_card_tree(
    State(state): State<AppState>,
    Query(filter): Query<CardFilterQuery>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.card_tree(filter.collection_id.as_deref()))
        .await
    {
        Ok(Ok(tree)) => Json(tree).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_get_card(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.get_card(&id)).await {
        Ok(Ok(card)) => Json(card).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::NOT_FOUND, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_create_card(
    State(state): State<AppState>,
    Json(req): Json<CreateCardReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.create_card(req)).await {
        Ok(Ok(card)) => (StatusCode::CREATED, Json(card)).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_pin_card(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<TogglePinReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.set_card_pinned(&id, req.pinned)).await {
        Ok(Ok(card)) => Json(card).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_link_card(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<LinkCardReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.link_card(&id, req)).await {
        Ok(Ok(card)) => Json(card).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_attach_video(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Json(req): Json<AttachVideoReq>,
) -> Response {
    let store = Arc::clone(&state.store);
    match tokio::task::spawn_blocking(move || store.attach_video(&id, req)).await {
        Ok(Ok(card)) => Json(card).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_delete_card(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
) -> Response {
    let store = Arc::clone(&state.store);
    let target_id = id.clone();
    match tokio::task::spawn_blocking(move || store.delete_card(&target_id)).await {
        Ok(Ok(())) => Json(json!({ "ok": true, "deleted_id": id })).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_card_related(
    State(state): State<AppState>,
    AxumPath(id): AxumPath<String>,
    Query(q): Query<RelatedQuery>,
) -> Response {
    let store = Arc::clone(&state.store);
    let lim = q.limit.unwrap_or(12);
    match tokio::task::spawn_blocking(move || store.card_associations(&id, lim)).await {
        Ok(Ok(dto)) => Json(dto).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::NOT_FOUND, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}

async fn api_search_cards(
    State(state): State<AppState>,
    Query(q): Query<SearchQuery>,
) -> Response {
    let store = Arc::clone(&state.store);
    let lim = q.limit.unwrap_or(24);
    match tokio::task::spawn_blocking(move || {
        store.search_cards(
            &q.q,
            q.collection_id.as_deref(),
            q.only_news,
            q.date.as_deref(),
            lim,
        )
    })
    .await
    {
        Ok(Ok(items)) => Json(items).into_response(),
        Ok(Err(e)) => err_resp(StatusCode::BAD_REQUEST, e),
        Err(e) => err_resp(StatusCode::INTERNAL_SERVER_ERROR, e.to_string()),
    }
}
