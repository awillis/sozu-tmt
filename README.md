# Sozu TMT (`sozu-tmt`)

**Sozu TMT** is a lightweight, single-user, non-production, web-only local Docker community tool for exploring and validating canonical `sozu-core` threat models (`*.sozu.textproto` and binary Protocol Buffers).

> **Scope & License (`LGPL-3.0-only`):** `sozu-tmt` is intended strictly for local, single-user, non-production exploration and policy testing. It provides a minimal browser interface over `sozu-core`'s Protobuf (`*_pb`) and canonical `textproto` (`*_textproto`) APIs.

## Features
- **Canonical `*.sozu.textproto` Editor & Formatter:** Parse, validate, and format models into canonical sorted Protobuf TextFormat via `sozu-core` (`v0.1.1`).
- **Protobuf Wire Conversion:** Encode and decode binary `model.Model` Protobuf payloads (`/api/pb/encode`, `/api/pb/decode`, `/api/pb/validate`, `/api/pb/propagate`, `/api/pb/audit`).
- **State-Based Graph Integrity & HWM Classification Propagation:** Inspect DAG/diagram integrity issues and High-Water-Mark propagated classifications across nodes.
- **Embedded Rego v1 Policy Evaluation:** Browse `sozu-core`'s bundled Rego starter policies and test custom Rego rules in-browser.
- **Zero-Auth Local Docker Deployment:** Binds to `127.0.0.1:8080` by default for single-user local usage.

## Quick Start

### Run Locally with Cargo
```bash
cargo run --release
# Open http://127.0.0.1:8080
```

### Run Locally with Docker / Podman
```bash
docker compose up --build
# Open http://127.0.0.1:8080
```

Or build and run the container directly:
```bash
docker build -t sozu-tmt:local .
docker run --rm -p 127.0.0.1:8080:8080 sozu-tmt:local
```

## Development & Verification
```bash
cargo fmt --all -- --check
cargo clippy --all-targets -- -D warnings
cargo test
```

## License
Licensed under the **GNU Lesser General Public License v3.0 only (`LGPL-3.0-only`)**. See [LICENSE](LICENSE).
