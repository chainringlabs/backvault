# syntax=docker/dockerfile:1.29@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# Multi-stage Dockerfile for BackVault — one static binary in a distroless static image.
# Platform: linux/amd64 only.
#
# The builder is the official Rust image on Alpine, whose toolchain targets musl natively and
# which ships gcc and musl-dev, so the one C-backed crate in the tree (ring, via rustls) builds
# without a package manager. `--locked` honours Cargo.lock exactly; crates.io is the only
# network access and only for those pinned versions. rust-toolchain.toml is excluded by
# .dockerignore so rustup never downloads a toolchain here (IMAGE-BUILD-008).
#
# The runtime is Chainguard's static image: no shell, no package manager, no interpreter,
# no libc. It holds exactly one file the project built. The restore tool is never copied in.
# It is pulled as the 3-day-delayed, signature-verified copy that chainringlabs/base-images
# publishes (`aged`), because cgr.dev gives Renovate no release date to wait on.

# ============================================
# Builder stage
# ============================================
FROM docker.io/library/rust:1.100.1-alpine@sha256:18f976945a72e7862f00f6aa3b3c96e4abb0db4316dbb098498b0eb1b936c915 AS builder

WORKDIR /build

COPY Cargo.toml Cargo.lock ./
COPY crates ./crates

RUN --mount=type=cache,target=/usr/local/cargo/registry \
    --mount=type=cache,target=/build/target \
    cargo build --release --locked -p backvault --target x86_64-unknown-linux-musl \
    && cp target/x86_64-unknown-linux-musl/release/backvault /backvault

# ============================================
# Runtime stage — distroless static
# ============================================
FROM ghcr.io/chainringlabs/base/static:aged@sha256:9616212efb30553fb3426d2ce6dc82ff0c0199b209052683a76401331b654b80

USER 1000:1000
WORKDIR /app

COPY --from=builder --chown=1000:1000 /backvault /app/backvault

ENV HOME=/app

ENTRYPOINT ["/app/backvault"]
