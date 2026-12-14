# syntax=docker/dockerfile:1

FROM --platform=$BUILDPLATFORM rust:1-trixie AS builder
ENV CARGO_SOLO_CACHE=/opt/cargo-solo
RUN apt-get update && apt-get install -y --no-install-recommends clang && \
  rm -rf /var/lib/apt/lists/* && \
  cargo install --locked cargo-solo && \
  cargo solo fetch --target x86_64-unknown-linux-musl --target aarch64-unknown-linux-musl

WORKDIR /app
COPY --parents Cargo.toml Cargo.lock src assets markdown ./
RUN --mount=type=cache,target=/usr/local/cargo/registry --mount=type=cache,target=/app/target \
  cargo solo build -r --target x86_64-unknown-linux-musl --target aarch64-unknown-linux-musl && \
  mkdir -p /out/linux/ && \
  cp target/x86_64-unknown-linux-musl/release/badges /out/linux/amd64 && \
  cp target/aarch64-unknown-linux-musl/release/badges /out/linux/arm64

FROM alpine:latest AS runtime
LABEL org.opencontainers.image.source="https://github.com/vladkens/badges"
WORKDIR /app

RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

ARG TARGETPLATFORM
COPY --from=builder /out/${TARGETPLATFORM} /app/badges

ENV HOST=0.0.0.0 PORT=8080
EXPOSE ${PORT}
HEALTHCHECK CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:${PORT}/health || exit 1

CMD ["/app/badges"]
