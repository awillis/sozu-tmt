//! Lightweight, single-user, non-production, web-only local community tool
//! backed by `sozu-core` (`CORE_ABI_VERSION = 1`).
//!
//! Licensed under `LGPL-3.0-only`.

use std::collections::BTreeMap;
use std::sync::Arc;

use axum::body::Bytes;
use axum::extract::State;
use axum::http::{header, StatusCode};
use axum::response::{Html, IntoResponse, Response};
use axum::routing::{get, post};
use axum::{Json, Router};
use serde::{Deserialize, Serialize};
use sozu_core::config::{
    resolve_with_descriptors, ConfigError, ConfigExtension, ConfigKeyDescriptor, ConfigValue,
    ConfigValueType, ResolveOptions, ResolvedConfig, SourceKind, SozuConfig,
};
use sozu_core::core::classification::Classification;
use sozu_core::core::finding::PolicyViolation;
use sozu_core::facade;
use sozu_core::graph::{propagate_model_classifications, validate_model, GraphIssue};
use sozu_core::policy::{builtins, CompiledPolicyEngine, PolicyEngine};
use sozu_core::proto::{encode_model, model_from_textproto, model_to_textproto};
use thiserror::Error;

const INDEX_HTML: &str = include_str!("../static/index.html");
const EXAMPLE_THREE_TIER: &str = include_str!("../examples/three_tier.sozu.textproto");
const EXAMPLE_CLEAN_API: &str = include_str!("../examples/clean_api.sozu.textproto");

/// Expected `sozu-core` ABI version (`Sprint A → 0.1.3`).
pub const EXPECTED_CORE_ABI_VERSION: u32 = 1;

/// Open-core `[tmt]` configuration extension using single-underscore `SOZU_TMT_*` env vars.
#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
pub struct TmtConfig {
    pub bind_addr: String,
    pub default_example: String,
}

impl Default for TmtConfig {
    fn default() -> Self {
        Self {
            bind_addr: "127.0.0.1:8080".to_string(),
            default_example: "three-tier".to_string(),
        }
    }
}

impl ConfigExtension for TmtConfig {
    fn descriptors() -> Vec<ConfigKeyDescriptor> {
        vec![
            ConfigKeyDescriptor {
                key: "tmt.bind_addr".to_string(),
                value_type: ConfigValueType::String,
                default_value: ConfigValue::String("127.0.0.1:8080".to_string()),
                env_var: Some("SOZU_TMT_BIND_ADDR".to_string()),
                ui_editable: false,
                secret: false,
                description: "HTTP bind address for the local single-user web server.".to_string(),
            },
            ConfigKeyDescriptor {
                key: "tmt.default_example".to_string(),
                value_type: ConfigValueType::String,
                default_value: ConfigValue::String("three-tier".to_string()),
                env_var: Some("SOZU_TMT_DEFAULT_EXAMPLE".to_string()),
                ui_editable: false,
                secret: false,
                description: "Default starter example loaded on page open.".to_string(),
            },
        ]
    }

    fn apply_values(&mut self, values: &BTreeMap<String, ConfigValue>) -> Result<(), ConfigError> {
        if let Some(ConfigValue::String(addr)) = values.get("tmt.bind_addr") {
            self.bind_addr = addr.clone();
        }
        if let Some(ConfigValue::String(ex)) = values.get("tmt.default_example") {
            self.default_example = ex.clone();
        }
        Ok(())
    }
}

/// Resolves effective `sozu-core` + `[tmt]` configuration with single-underscore `SOZU_*` env overrides.
pub fn resolve_tmt_config() -> ResolvedConfig {
    let options = ResolveOptions::default();
    let descriptors = TmtConfig::descriptors();
    resolve_with_descriptors(&descriptors, &options).unwrap_or_else(|_| ResolvedConfig {
        config: SozuConfig::default(),
        entries: BTreeMap::new(),
        layer_paths: Default::default(),
        diagnostics: vec!["failed to load layered TOML config; using compiled defaults".into()],
    })
}

#[derive(Debug, Error)]
pub enum ApiError {
    #[error("{0}")]
    BadRequest(String),
    #[error("{0}")]
    UnprocessableEntity(String),
    #[error("{0}")]
    Internal(String),
}

impl IntoResponse for ApiError {
    fn into_response(self) -> Response {
        let (status, msg) = match self {
            ApiError::BadRequest(m) => (StatusCode::BAD_REQUEST, m),
            ApiError::UnprocessableEntity(m) => (StatusCode::UNPROCESSABLE_ENTITY, m),
            ApiError::Internal(m) => (StatusCode::INTERNAL_SERVER_ERROR, m),
        };
        (status, Json(ErrorBody { error: msg })).into_response()
    }
}

#[derive(Debug, Serialize)]
struct ErrorBody {
    error: String,
}

#[derive(Clone)]
pub struct AppState {
    builtin_engine: Arc<CompiledPolicyEngine>,
    effective_config: Arc<ResolvedConfig>,
}

impl Default for AppState {
    fn default() -> Self {
        let engine = PolicyEngine::with_builtins()
            .compile()
            .expect("built-in sozu-core Rego policies must compile");
        Self {
            builtin_engine: Arc::new(engine),
            effective_config: Arc::new(resolve_tmt_config()),
        }
    }
}

#[derive(Debug, Serialize)]
struct HealthResponse {
    status: &'static str,
    service: &'static str,
    version: &'static str,
    core_abi_version: u32,
    mode: &'static str,
}

#[derive(Debug, Serialize)]
struct ConfigEntryView {
    key: String,
    value: String,
    source: String,
    env_locked: bool,
    description: String,
}

#[derive(Debug, Serialize)]
struct EffectiveConfigResponse {
    entries: Vec<ConfigEntryView>,
    diagnostics: Vec<String>,
}

#[derive(Debug, Serialize)]
struct ExampleModel {
    id: &'static str,
    title: &'static str,
    textproto: &'static str,
}

#[derive(Debug, Deserialize)]
struct AuditTextprotoRequest {
    textproto: String,
    #[serde(default = "default_true")]
    include_builtins: bool,
    #[serde(default)]
    extra_policies: BTreeMap<String, String>,
}

fn default_true() -> bool {
    true
}

#[derive(Debug, Serialize)]
struct NodeSummary {
    id: String,
    name: String,
    node_type: String,
    provenance: String,
    boundary_ids: Vec<String>,
    declared_classification: Classification,
    propagated_classification: Classification,
    hwm_escalated: bool,
}

#[derive(Debug, Serialize)]
struct FlowSummary {
    id: String,
    name: String,
    source: String,
    source_name: String,
    target: String,
    target_name: String,
    auth_required: bool,
}

#[derive(Debug, Serialize)]
struct DiagramSummary {
    id: String,
    name: String,
    nodes: Vec<NodeSummary>,
    flows: Vec<FlowSummary>,
    boundaries: Vec<String>,
    container_count: usize,
    port_count: usize,
}

#[derive(Debug, Serialize)]
struct AuditWebResponse {
    model_id: String,
    model_name: String,
    canonical_textproto: String,
    protobuf_byte_len: usize,
    diagrams: Vec<DiagramSummary>,
    issues: Vec<GraphIssue>,
    violations: Vec<PolicyViolation>,
}

/// Builds the single-user local web router backed by native `sozu-core` APIs and cached `CompiledPolicyEngine`.
pub fn build_router() -> Router {
    build_router_with_state(AppState::default())
}

pub fn build_router_with_state(state: AppState) -> Router {
    assert_eq!(
        facade::abi_version(),
        EXPECTED_CORE_ABI_VERSION,
        "sozu-core ABI version mismatch"
    );

    Router::new()
        .route("/", get(index_handler))
        .route("/healthz", get(healthz_handler))
        .route("/api/config/effective", get(effective_config_handler))
        .route("/api/examples", get(examples_handler))
        .route("/api/policies/builtins", get(builtin_policies_handler))
        .route("/api/textproto/format", post(format_textproto_handler))
        .route("/api/pb/encode", post(pb_encode_handler))
        .route("/api/pb/decode", post(pb_decode_handler))
        .route("/api/pb/validate", post(pb_validate_handler))
        .route("/api/pb/propagate", post(pb_propagate_handler))
        .route("/api/pb/audit", post(pb_audit_handler))
        .route("/api/audit", post(web_audit_handler))
        .with_state(state)
}

async fn index_handler() -> Html<&'static str> {
    Html(INDEX_HTML)
}

async fn healthz_handler() -> Json<HealthResponse> {
    Json(HealthResponse {
        status: "ok",
        service: "sozu-tmt",
        version: env!("CARGO_PKG_VERSION"),
        core_abi_version: facade::abi_version(),
        mode: "single-user-local-non-production",
    })
}

async fn effective_config_handler(State(state): State<AppState>) -> Json<EffectiveConfigResponse> {
    let entries = state
        .effective_config
        .entries
        .values()
        .filter(|e| !e.secret)
        .map(|e| {
            let source = match &e.source {
                SourceKind::Default => "default".to_string(),
                SourceKind::Inherited(p) => format!("inherited:{}", p.display()),
                SourceKind::System(p) => format!("system:{}", p.display()),
                SourceKind::Workspace(p) => format!("workspace:{}", p.display()),
                SourceKind::UserBase(p) => format!("user_base:{}", p.display()),
                SourceKind::UserUiDelta(p) => format!("user_delta:{}", p.display()),
                SourceKind::Env(v) => format!("env:{v}"),
            };
            ConfigEntryView {
                key: e.key.clone(),
                value: format!("{:?}", e.effective_value),
                source,
                env_locked: e.env_locked,
                description: e.description.clone(),
            }
        })
        .collect();

    Json(EffectiveConfigResponse {
        entries,
        diagnostics: state.effective_config.diagnostics.clone(),
    })
}

async fn examples_handler() -> Json<Vec<ExampleModel>> {
    Json(vec![
        ExampleModel {
            id: "three-tier",
            title: "Three-Tier Web App (with finding)",
            textproto: EXAMPLE_THREE_TIER,
        },
        ExampleModel {
            id: "clean-api",
            title: "Authenticated Service & Store (clean)",
            textproto: EXAMPLE_CLEAN_API,
        },
    ])
}

async fn builtin_policies_handler() -> Json<BTreeMap<String, String>> {
    let map = builtins::builtin_policies()
        .into_iter()
        .map(|(k, v)| (k.to_string(), v.to_string()))
        .collect();
    Json(map)
}

async fn format_textproto_handler(body: String) -> Result<Response, ApiError> {
    let model = model_from_textproto(&body).map_err(|e| ApiError::BadRequest(e.to_string()))?;
    let canonical = model_to_textproto(&model);
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "text/plain; charset=utf-8")],
        canonical,
    )
        .into_response())
}

async fn pb_encode_handler(body: String) -> Result<Response, ApiError> {
    let bytes =
        facade::model_textproto_to_proto(&body).map_err(|e| ApiError::BadRequest(e.to_string()))?;
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "application/x-protobuf")],
        bytes,
    )
        .into_response())
}

async fn pb_decode_handler(body: Bytes) -> Result<Response, ApiError> {
    let canonical =
        facade::model_proto_to_textproto(&body).map_err(|e| ApiError::BadRequest(e.to_string()))?;
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "text/plain; charset=utf-8")],
        canonical,
    )
        .into_response())
}

async fn pb_validate_handler(body: Bytes) -> Result<Response, ApiError> {
    let issue_list_pb =
        facade::validate_model_pb(&body).map_err(|e| ApiError::BadRequest(e.to_string()))?;
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "application/x-protobuf")],
        issue_list_pb,
    )
        .into_response())
}

async fn pb_propagate_handler(body: Bytes) -> Result<Response, ApiError> {
    let prop_pb = facade::propagate_model_classifications_pb(&body)
        .map_err(|e| ApiError::BadRequest(e.to_string()))?;
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "application/x-protobuf")],
        prop_pb,
    )
        .into_response())
}

async fn pb_audit_handler(body: Bytes) -> Result<Response, ApiError> {
    let audit_pb =
        facade::audit_model_pb(&body).map_err(|e| ApiError::UnprocessableEntity(e.to_string()))?;
    Ok((
        StatusCode::OK,
        [(header::CONTENT_TYPE, "application/x-protobuf")],
        audit_pb,
    )
        .into_response())
}

/// Evaluates `textproto` directly against native `sozu_core` Rust types and the
/// cached `CompiledPolicyEngine`, avoiding redundant Protobuf round-trips.
async fn web_audit_handler(
    State(state): State<AppState>,
    Json(req): Json<AuditTextprotoRequest>,
) -> Result<Json<AuditWebResponse>, ApiError> {
    let model =
        model_from_textproto(&req.textproto).map_err(|e| ApiError::BadRequest(e.to_string()))?;
    let canonical_textproto = model_to_textproto(&model);
    let protobuf_byte_len = encode_model(&model).len();

    let issues = validate_model(&model);
    let propagated = propagate_model_classifications(&model);

    let violations = if req.include_builtins && req.extra_policies.is_empty() {
        state
            .builtin_engine
            .evaluate_model(&model)
            .map_err(|e| ApiError::UnprocessableEntity(e.to_string()))?
    } else {
        let mut engine = if req.include_builtins {
            PolicyEngine::with_builtins()
        } else {
            PolicyEngine::new()
        };
        for (id, src) in &req.extra_policies {
            engine.add_policy(id, src);
        }
        engine
            .evaluate_model(&model)
            .map_err(|e| ApiError::UnprocessableEntity(e.to_string()))?
    };

    let mut diagrams = Vec::new();
    for (diag_id, diagram) in &model.diagrams {
        let diag_prop = propagated.get(diag_id);
        let mut endpoint_names: BTreeMap<&str, &str> = BTreeMap::new();
        for n in &diagram.nodes {
            endpoint_names.insert(&n.id, &n.name);
        }
        for c in &diagram.container_stencils {
            endpoint_names.insert(&c.id, &c.name);
        }

        let nodes = diagram
            .nodes
            .iter()
            .map(|n| {
                let eff = diag_prop
                    .and_then(|m| m.get(&n.id))
                    .cloned()
                    .unwrap_or_else(|| n.attributes.classification.clone());
                let hwm_escalated = eff != n.attributes.classification;
                NodeSummary {
                    id: n.id.clone(),
                    name: n.name.clone(),
                    node_type: format!("{:?}", n.node_type),
                    provenance: n.provenance.as_str().to_string(),
                    boundary_ids: n.boundary_ids.clone(),
                    declared_classification: n.attributes.classification.clone(),
                    propagated_classification: eff,
                    hwm_escalated,
                }
            })
            .collect();

        let flows = diagram
            .flows
            .iter()
            .map(|f| FlowSummary {
                id: f.id.clone(),
                name: f.name.clone(),
                source_name: endpoint_names
                    .get(f.source.as_str())
                    .copied()
                    .unwrap_or(&f.source)
                    .to_string(),
                source: f.source.clone(),
                target_name: endpoint_names
                    .get(f.target.as_str())
                    .copied()
                    .unwrap_or(&f.target)
                    .to_string(),
                target: f.target.clone(),
                auth_required: f.attributes.auth_required,
            })
            .collect();

        let boundaries = diagram
            .boundaries
            .iter()
            .map(|b| format!("{} ({})", b.name, b.id))
            .collect();

        diagrams.push(DiagramSummary {
            id: diagram.id.clone(),
            name: diagram.name.clone(),
            nodes,
            flows,
            boundaries,
            container_count: diagram.container_stencils.len(),
            port_count: diagram.ports.len(),
        });
    }

    Ok(Json(AuditWebResponse {
        model_id: model.id,
        model_name: model.name,
        canonical_textproto,
        protobuf_byte_len,
        diagrams,
        issues,
        violations,
    }))
}
