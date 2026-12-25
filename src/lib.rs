//! Lightweight, single-user, non-production, web-only local community tool
//! backed by `sozu-core` `v0.1.1` (`*_pb` and `*_textproto` APIs).
//!
//! Licensed under `LGPL-3.0-only`.

use std::collections::BTreeMap;

use axum::body::Bytes;
use axum::http::{header, StatusCode};
use axum::response::{Html, IntoResponse, Response};
use axum::routing::{get, post};
use axum::{Json, Router};
use prost::Message;
use serde::{Deserialize, Serialize};
use sozu_core::core::classification::Classification;
use sozu_core::core::finding::PolicyViolation;
use sozu_core::facade;
use sozu_core::graph::GraphIssue;
use sozu_core::proto::engine::{
    decode_audit_response, ProtoEvaluateModelRequest, ProtoPolicyMap,
    ProtoPropagateModelClassificationsResponse,
};
use sozu_core::proto::{decode_model, ProtoModel};

const INDEX_HTML: &str = include_str!("../static/index.html");

/// Expected `sozu-core` ABI version (`v0.1.1`).
pub const EXPECTED_CORE_ABI_VERSION: u32 = 2;

const EXAMPLE_THREE_TIER: &str = r#"id: "tmt:model:example-three-tier"
name: "Three-Tier Web Application (Starter)"
description: "Simple generic starter model with an unauthenticated database flow to demonstrate Rego diagnostics."
diagrams {
  id: "tmt:diagram:root"
  name: "System Context"
  nodes {
    id: "tmt:node:browser"
    name: "Web Browser"
    node_type: NODE_TYPE_CLIENT
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      classification {
        origin: ORIGIN_UNTRUSTED_EXTERNAL
      }
    }
  }
  nodes {
    id: "tmt:node:api"
    name: "Application API"
    node_type: NODE_TYPE_SERVICE
    provenance: ENTITY_PROVENANCE_MANUAL
    boundary_ids: "tmt:boundary:app-zone"
    attributes {
      classification {
        sensitivity: SENSITIVITY_CONFIDENTIAL
        integrity: INTEGRITY_TRANSPORT_VERIFIED
        origin: ORIGIN_INTERNAL_SERVICE
      }
    }
  }
  nodes {
    id: "tmt:node:db"
    name: "Primary Database"
    node_type: NODE_TYPE_DATABASE
    provenance: ENTITY_PROVENANCE_MANUAL
    boundary_ids: "tmt:boundary:app-zone"
    attributes {
      classification {
        sensitivity: SENSITIVITY_RESTRICTED
        integrity: INTEGRITY_SIGNED_IMMUTABLE
        impact: IMPACT_HIGH
        tlp: TLP_AMBER
        ttl: TTL_MULTI_YEAR
        caveats: "pii"
      }
    }
  }
  flows {
    id: "tmt:flow:browser-to-api"
    name: "HTTPS Request"
    flow_type: FLOW_TYPE_DATA
    source: "tmt:node:browser"
    target: "tmt:node:api"
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      auth_required: true
    }
  }
  flows {
    id: "tmt:flow:api-to-db"
    name: "Unauthenticated SQL Query"
    flow_type: FLOW_TYPE_DATA
    source: "tmt:node:api"
    target: "tmt:node:db"
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      auth_required: false
    }
  }
  boundaries {
    id: "tmt:boundary:app-zone"
    name: "Private Application Perimeter"
    boundary_type: BOUNDARY_TYPE_PERIMETER
    provenance: ENTITY_PROVENANCE_MANUAL
  }
}
entry_points {
  key: "default"
  value: "tmt:diagram:root"
}
"#;

const EXAMPLE_CLEAN_API: &str = r#"id: "tmt:model:example-clean-api"
name: "Authenticated Service & Store (Clean)"
description: "Generic starter model where sensitive data flows enforce authentication."
diagrams {
  id: "tmt:diagram:main"
  name: "Main Architecture"
  nodes {
    id: "tmt:node:client"
    name: "External Client"
    node_type: NODE_TYPE_CLIENT
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      classification {
        origin: ORIGIN_UNTRUSTED_EXTERNAL
      }
    }
  }
  nodes {
    id: "tmt:node:gateway"
    name: "API Gateway"
    node_type: NODE_TYPE_SERVER
    provenance: ENTITY_PROVENANCE_MANUAL
    boundary_ids: "tmt:boundary:vpc"
    attributes {
      classification {
        sensitivity: SENSITIVITY_INTERNAL
        integrity: INTEGRITY_TRANSPORT_VERIFIED
        origin: ORIGIN_INTERNAL_SERVICE
      }
    }
  }
  nodes {
    id: "tmt:node:store"
    name: "Encrypted Store"
    node_type: NODE_TYPE_DATABASE
    provenance: ENTITY_PROVENANCE_MANUAL
    boundary_ids: "tmt:boundary:vpc"
    attributes {
      classification {
        sensitivity: SENSITIVITY_CONFIDENTIAL
        integrity: INTEGRITY_SIGNED_IMMUTABLE
        impact: IMPACT_MODERATE
        tlp: TLP_GREEN
        ttl: TTL_OPERATIONAL
      }
    }
  }
  flows {
    id: "tmt:flow:ingress"
    name: "Authenticated Ingress"
    flow_type: FLOW_TYPE_DATA
    source: "tmt:node:client"
    target: "tmt:node:gateway"
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      auth_required: true
    }
  }
  flows {
    id: "tmt:flow:query"
    name: "Mutual TLS DB Query"
    flow_type: FLOW_TYPE_DATA
    source: "tmt:node:gateway"
    target: "tmt:node:store"
    provenance: ENTITY_PROVENANCE_MANUAL
    attributes {
      auth_required: true
    }
  }
  boundaries {
    id: "tmt:boundary:vpc"
    name: "Application Perimeter"
    boundary_type: BOUNDARY_TYPE_PERIMETER
    provenance: ENTITY_PROVENANCE_MANUAL
  }
}
entry_points {
  key: "default"
  value: "tmt:diagram:main"
}
"#;

#[derive(Debug, Serialize)]
struct HealthResponse {
    status: &'static str,
    service: &'static str,
    version: &'static str,
    core_abi_version: u32,
    mode: &'static str,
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
}

#[derive(Debug, Serialize)]
struct FlowSummary {
    id: String,
    name: String,
    source: String,
    target: String,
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

#[derive(Debug, Serialize)]
struct ErrorBody {
    error: String,
}

fn error_response(status: StatusCode, msg: impl Into<String>) -> Response {
    (status, Json(ErrorBody { error: msg.into() })).into_response()
}

/// Builds the single-user local web router backed by `sozu-core` `*_pb` and `*_textproto`.
pub fn build_router() -> Router {
    assert_eq!(
        facade::abi_version(),
        EXPECTED_CORE_ABI_VERSION,
        "sozu-core ABI version mismatch"
    );

    Router::new()
        .route("/", get(index_handler))
        .route("/healthz", get(healthz_handler))
        .route("/api/examples", get(examples_handler))
        .route("/api/policies/builtins", get(builtin_policies_handler))
        .route("/api/textproto/format", post(format_textproto_handler))
        .route("/api/pb/encode", post(pb_encode_handler))
        .route("/api/pb/decode", post(pb_decode_handler))
        .route("/api/pb/validate", post(pb_validate_handler))
        .route("/api/pb/propagate", post(pb_propagate_handler))
        .route("/api/pb/audit", post(pb_audit_handler))
        .route("/api/audit", post(web_audit_handler))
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

async fn builtin_policies_handler() -> Response {
    let pb = facade::builtin_policies_pb();
    match ProtoPolicyMap::decode(pb.as_slice()) {
        Ok(map) => Json(map.policies).into_response(),
        Err(err) => error_response(
            StatusCode::INTERNAL_SERVER_ERROR,
            format!("failed to decode builtin policies: {err}"),
        ),
    }
}

async fn format_textproto_handler(body: String) -> Response {
    let pb = match facade::model_textproto_to_proto(&body) {
        Ok(bytes) => bytes,
        Err(err) => return error_response(StatusCode::BAD_REQUEST, err.to_string()),
    };
    match facade::model_proto_to_textproto(&pb) {
        Ok(canonical) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "text/plain; charset=utf-8")],
            canonical,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::BAD_REQUEST, err.to_string()),
    }
}

async fn pb_encode_handler(body: String) -> Response {
    match facade::model_textproto_to_proto(&body) {
        Ok(bytes) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "application/x-protobuf")],
            bytes,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::BAD_REQUEST, err.to_string()),
    }
}

async fn pb_decode_handler(body: Bytes) -> Response {
    match facade::model_proto_to_textproto(&body) {
        Ok(canonical) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "text/plain; charset=utf-8")],
            canonical,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::BAD_REQUEST, err.to_string()),
    }
}

async fn pb_validate_handler(body: Bytes) -> Response {
    match facade::validate_model_pb(&body) {
        Ok(issue_list_pb) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "application/x-protobuf")],
            issue_list_pb,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::BAD_REQUEST, err.to_string()),
    }
}

async fn pb_propagate_handler(body: Bytes) -> Response {
    match facade::propagate_model_classifications_pb(&body) {
        Ok(prop_pb) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "application/x-protobuf")],
            prop_pb,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::BAD_REQUEST, err.to_string()),
    }
}

async fn pb_audit_handler(body: Bytes) -> Response {
    match facade::audit_model_pb(&body) {
        Ok(audit_pb) => (
            StatusCode::OK,
            [(header::CONTENT_TYPE, "application/x-protobuf")],
            audit_pb,
        )
            .into_response(),
        Err(err) => error_response(StatusCode::UNPROCESSABLE_ENTITY, err.to_string()),
    }
}

async fn web_audit_handler(Json(req): Json<AuditTextprotoRequest>) -> Response {
    let model_pb = match facade::model_textproto_to_proto(&req.textproto) {
        Ok(bytes) => bytes,
        Err(err) => return error_response(StatusCode::BAD_REQUEST, err.to_string()),
    };

    let canonical_textproto = match facade::model_proto_to_textproto(&model_pb) {
        Ok(text) => text,
        Err(err) => return error_response(StatusCode::BAD_REQUEST, err.to_string()),
    };

    let proto_model = match ProtoModel::decode(model_pb.as_slice()) {
        Ok(m) => m,
        Err(err) => {
            return error_response(
                StatusCode::BAD_REQUEST,
                format!("protobuf decode failed: {err}"),
            )
        }
    };

    let eval_req = ProtoEvaluateModelRequest {
        model: Some(proto_model),
        include_builtins: req.include_builtins,
        extra_policies: req.extra_policies,
        metadata_catalog: None,
    };

    let audit_pb = match facade::audit_model_pb(&eval_req.encode_to_vec()) {
        Ok(bytes) => bytes,
        Err(err) => return error_response(StatusCode::UNPROCESSABLE_ENTITY, err.to_string()),
    };

    let (issues, violations) = match decode_audit_response(&audit_pb) {
        Ok(pair) => pair,
        Err(err) => {
            return error_response(
                StatusCode::INTERNAL_SERVER_ERROR,
                format!("audit response decode failed: {err}"),
            )
        }
    };

    let prop_pb = match facade::propagate_model_classifications_pb(&model_pb) {
        Ok(bytes) => bytes,
        Err(err) => return error_response(StatusCode::BAD_REQUEST, err.to_string()),
    };

    let prop_proto = match ProtoPropagateModelClassificationsResponse::decode(prop_pb.as_slice()) {
        Ok(p) => p,
        Err(err) => {
            return error_response(
                StatusCode::INTERNAL_SERVER_ERROR,
                format!("propagation response decode failed: {err}"),
            )
        }
    };

    let mut propagated: BTreeMap<String, BTreeMap<String, Classification>> = BTreeMap::new();
    for (diag_id, diag_cls) in prop_proto.diagrams {
        let mut node_map = BTreeMap::new();
        for (node_id, proto_cls) in diag_cls.node_classifications {
            if let Ok(cls) = Classification::try_from(proto_cls) {
                node_map.insert(node_id, cls);
            }
        }
        propagated.insert(diag_id, node_map);
    }

    let model = match decode_model(&model_pb) {
        Ok(m) => m,
        Err(err) => return error_response(StatusCode::BAD_REQUEST, err.to_string()),
    };

    let mut diagrams = Vec::new();
    for (diag_id, diagram) in &model.diagrams {
        let diag_prop = propagated.get(diag_id);
        let nodes = diagram
            .nodes
            .iter()
            .map(|n| {
                let eff = diag_prop
                    .and_then(|m| m.get(&n.id))
                    .cloned()
                    .unwrap_or_else(|| n.attributes.classification.clone());
                NodeSummary {
                    id: n.id.clone(),
                    name: n.name.clone(),
                    node_type: format!("{:?}", n.node_type),
                    provenance: n.provenance.as_str().to_string(),
                    boundary_ids: n.boundary_ids.clone(),
                    declared_classification: n.attributes.classification.clone(),
                    propagated_classification: eff,
                }
            })
            .collect();

        let flows = diagram
            .flows
            .iter()
            .map(|f| FlowSummary {
                id: f.id.clone(),
                name: f.name.clone(),
                source: f.source.clone(),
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

    Json(AuditWebResponse {
        model_id: model.id,
        model_name: model.name,
        canonical_textproto,
        protobuf_byte_len: model_pb.len(),
        diagrams,
        issues,
        violations,
    })
    .into_response()
}
