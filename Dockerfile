# Multi-stage build for Sozu TMT (LGPL-3.0-only, single-user local non-production web tool)
FROM rust:1-bookworm AS builder

WORKDIR /app
COPY Cargo.toml Cargo.lock* ./
COPY src ./src
COPY static ./static

RUN cargo build --release --locked 2>/dev/null || cargo build --release

FROM debian:bookworm-slim AS runtime

RUN useradd --create-home --shell /usr/sbin/nologin sozu
WORKDIR /home/sozu

COPY --from=builder /app/target/release/sozu-tmt /usr/local/bin/sozu-tmt

ENV SOZU_TMT_ADDR=0.0.0.0:8080
EXPOSE 8080

USER sozu
ENTRYPOINT ["/usr/local/bin/sozu-tmt"]
