use axum::body::Body;
use axum::http::{header, Request, StatusCode};
use http_body_util::BodyExt;
use prost::Message;
use serde_json::Value;
use sozu_core::proto::engine::{
    decode_audit_response, decode_graph_issues, ProtoEvaluateModelRequest,
    ProtoPropagateModelClassificationsResponse,
};
use sozu_core::proto::ProtoModel;
use sozu_tmt::{build_router, EXPECTED_CORE_ABI_VERSION};
use tower::ServiceExt;

#[tokio::test]
async fn healthz_config_and_index_serve_web_only_community_tool() {
    let app = build_router();

    let health_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/healthz")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(health_resp.status(), StatusCode::OK);
    let body = health_resp.into_body().collect().await.unwrap().to_bytes();
    let json: Value = serde_json::from_slice(&body).unwrap();
    assert_eq!(json["status"], "ok");
    assert_eq!(json["service"], "sozu-tmt");
    assert_eq!(json["version"], "0.1.1");
    assert_eq!(json["core_abi_version"], EXPECTED_CORE_ABI_VERSION);
    assert_eq!(json["core_abi_version"], 1);
    assert_eq!(json["mode"], "single-user-local-non-production");

    let cfg_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/config/effective")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(cfg_resp.status(), StatusCode::OK);
    let cfg_json: Value =
        serde_json::from_slice(&cfg_resp.into_body().collect().await.unwrap().to_bytes()).unwrap();
    assert!(cfg_json["entries"].is_array());

    let index_resp = app
        .oneshot(Request::builder().uri("/").body(Body::empty()).unwrap())
        .await
        .unwrap();
    assert_eq!(index_resp.status(), StatusCode::OK);
    let html = String::from_utf8(
        index_resp
            .into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes()
            .to_vec(),
    )
    .unwrap();
    assert!(html.contains("Sozu TMT"));
    assert!(html.contains("LGPL-3.0-only"));
    assert!(html.contains("settingsDialog"));
}

#[tokio::test]
async fn textproto_format_and_pb_wire_endpoints_roundtrip_deterministically() {
    let app = build_router();

    let ex_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/examples")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(ex_resp.status(), StatusCode::OK);
    let ex_json: Value =
        serde_json::from_slice(&ex_resp.into_body().collect().await.unwrap().to_bytes()).unwrap();
    let sample_text = ex_json[0]["textproto"].as_str().unwrap().to_string();

    // 1. Canonical format
    let fmt_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/textproto/format")
                .header(header::CONTENT_TYPE, "text/plain")
                .body(Body::from(sample_text.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(fmt_resp.status(), StatusCode::OK);
    let canonical_1 = String::from_utf8(
        fmt_resp
            .into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes()
            .to_vec(),
    )
    .unwrap();

    // 2. textproto -> Protobuf wire bytes -> textproto must be byte-identical
    let pb_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/pb/encode")
                .header(header::CONTENT_TYPE, "text/plain")
                .body(Body::from(canonical_1.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(pb_resp.status(), StatusCode::OK);
    let model_pb = pb_resp.into_body().collect().await.unwrap().to_bytes();
    assert!(!model_pb.is_empty());

    let decode_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/pb/decode")
                .header(header::CONTENT_TYPE, "application/x-protobuf")
                .body(Body::from(model_pb.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(decode_resp.status(), StatusCode::OK);
    let canonical_2 = String::from_utf8(
        decode_resp
            .into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes()
            .to_vec(),
    )
    .unwrap();
    assert_eq!(canonical_1, canonical_2);

    // 3. Validate model via Protobuf endpoint
    let val_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/pb/validate")
                .header(header::CONTENT_TYPE, "application/x-protobuf")
                .body(Body::from(model_pb.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(val_resp.status(), StatusCode::OK);
    let issues =
        decode_graph_issues(&val_resp.into_body().collect().await.unwrap().to_bytes()).unwrap();
    assert!(issues.is_empty());

    // 4. Propagate model classifications via Protobuf endpoint
    let prop_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/pb/propagate")
                .header(header::CONTENT_TYPE, "application/x-protobuf")
                .body(Body::from(model_pb.clone()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(prop_resp.status(), StatusCode::OK);
    let prop_msg = ProtoPropagateModelClassificationsResponse::decode(
        prop_resp.into_body().collect().await.unwrap().to_bytes(),
    )
    .unwrap();
    assert!(prop_msg.diagrams.contains_key("tmt:diagram:root"));

    // 5. Audit model via Protobuf endpoint
    let proto_model = ProtoModel::decode(model_pb.as_ref()).unwrap();
    let eval_req = ProtoEvaluateModelRequest {
        model: Some(proto_model),
        include_builtins: true,
        extra_policies: Default::default(),
        metadata_catalog: None,
    };
    let audit_pb_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/pb/audit")
                .header(header::CONTENT_TYPE, "application/x-protobuf")
                .body(Body::from(eval_req.encode_to_vec()))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(audit_pb_resp.status(), StatusCode::OK);
    let (audit_issues, audit_violations) = decode_audit_response(
        &audit_pb_resp
            .into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes(),
    )
    .unwrap();
    assert!(audit_issues.is_empty());
    assert!(
        !audit_violations.is_empty(),
        "starter three-tier example has an unauthenticated sensitive flow"
    );
    assert!(audit_violations
        .iter()
        .all(|v| v.fingerprint.starts_with("sha256:")));
}

#[tokio::test]
async fn web_audit_and_builtin_policies_work_end_to_end() {
    let app = build_router();

    let builtins_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/policies/builtins")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(builtins_resp.status(), StatusCode::OK);
    let builtins: Value = serde_json::from_slice(
        &builtins_resp
            .into_body()
            .collect()
            .await
            .unwrap()
            .to_bytes(),
    )
    .unwrap();
    assert!(builtins.as_object().unwrap().len() >= 3);

    let ex_resp = app
        .clone()
        .oneshot(
            Request::builder()
                .uri("/api/examples")
                .body(Body::empty())
                .unwrap(),
        )
        .await
        .unwrap();
    let examples: Value =
        serde_json::from_slice(&ex_resp.into_body().collect().await.unwrap().to_bytes()).unwrap();
    let clean_text = examples[1]["textproto"].as_str().unwrap();

    let audit_resp = app
        .oneshot(
            Request::builder()
                .method("POST")
                .uri("/api/audit")
                .header(header::CONTENT_TYPE, "application/json")
                .body(Body::from(
                    serde_json::json!({
                        "textproto": clean_text,
                        "include_builtins": true,
                        "extra_policies": {}
                    })
                    .to_string(),
                ))
                .unwrap(),
        )
        .await
        .unwrap();
    assert_eq!(audit_resp.status(), StatusCode::OK);
    let payload: Value =
        serde_json::from_slice(&audit_resp.into_body().collect().await.unwrap().to_bytes())
            .unwrap();
    assert_eq!(payload["issues"].as_array().unwrap().len(), 0);
    assert_eq!(payload["violations"].as_array().unwrap().len(), 0);
    assert_eq!(payload["diagrams"].as_array().unwrap().len(), 1);
    let flow = &payload["diagrams"][0]["flows"][0];
    assert_eq!(flow["source_name"], "External Client");
    assert_eq!(flow["target_name"], "API Gateway");
}
