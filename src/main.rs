use std::net::SocketAddr;

use sozu_tmt::{build_router, EXPECTED_CORE_ABI_VERSION};
use tokio::net::TcpListener;

#[tokio::main]
async fn main() {
    let addr_str = std::env::var("SOZU_TMT_BIND_ADDR")
        .or_else(|_| std::env::var("SOZU_TMT_ADDR"))
        .unwrap_or_else(|_| "127.0.0.1:8080".to_string());

    let addr: SocketAddr = addr_str.parse().expect(
        "SOZU_TMT_BIND_ADDR / SOZU_TMT_ADDR must be a valid socket address (e.g. 127.0.0.1:8080)",
    );

    let listener = TcpListener::bind(addr)
        .await
        .expect("failed to bind TCP listener for sozu-tmt");

    println!(
        "sozu-tmt v{} (LGPL-3.0-only, core ABI v{}, single-user local web tool) listening on http://{addr}",
        env!("CARGO_PKG_VERSION"),
        EXPECTED_CORE_ABI_VERSION
    );

    let app = build_router();
    axum::serve(listener, app)
        .with_graceful_shutdown(shutdown_signal())
        .await
        .expect("sozu-tmt HTTP server failed");
}

async fn shutdown_signal() {
    let _ = tokio::signal::ctrl_c().await;
    println!("sozu-tmt shutting down");
}
