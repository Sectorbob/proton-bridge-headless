# Proton Mail Bridge, headless: the Go bridge alone (Proton's `cmd/Desktop-Bridge`, as built by
# their Makefile's `proton-bridge` target), without the Qt GUI (`bridge-gui`) or the launcher.
# Built from Proton's source at a pinned commit; arm64 and amd64.

ARG GO_IMAGE=docker.io/library/golang:1.26-trixie@sha256:d4ca7b1da911392371dfaa6475e733b7a6426da36ab8d28ccc7b0899c8191cf9
ARG RUN_IMAGE=docker.io/library/debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0

FROM ${GO_IMAGE} AS build
ARG BRIDGE_VERSION
ARG BRIDGE_COMMIT
RUN test -n "$BRIDGE_VERSION" && test -n "$BRIDGE_COMMIT" \
 && apt-get update && apt-get install -y --no-install-recommends libfido2-dev libcbor-dev libssl-dev libsecret-1-dev \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /src
# The tag, then a check that it still names the pinned commit.
RUN git clone --quiet --depth 1 --branch "v${BRIDGE_VERSION}" https://github.com/ProtonMail/proton-bridge.git . \
 && test "$(git rev-parse HEAD)" = "$BRIDGE_COMMIT" \
 || { echo "v${BRIDGE_VERSION} is not ${BRIDGE_COMMIT}" >&2; exit 1; }
# `make proton-bridge` builds ./cmd/Desktop-Bridge into ./bridge: no GUI, no launcher.
RUN make proton-bridge BRIDGE_APP_VERSION="${BRIDGE_VERSION}" \
 && ./bridge --version \
 && if ldd ./bridge | grep -i qt; then echo "bridge links Qt" >&2; exit 1; fi

FROM ${RUN_IMAGE}
ARG BRIDGE_VERSION
ARG BRIDGE_COMMIT
# libfido2 (security-key login) and libsecret (a keychain helper) are linked in; gpg + pass hold
# the key that encrypts Bridge's vault.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates libfido2-1 libsecret-1-0 pass gnupg \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --uid 8143 --home-dir /data --no-create-home --shell /usr/sbin/nologin bridge
COPY --from=build /src/bridge /usr/local/bin/bridge
COPY --from=build /src/LICENSE /usr/share/doc/proton-bridge/LICENSE
COPY entrypoint.sh /usr/local/bin/entrypoint
LABEL org.opencontainers.image.title="proton-bridge-headless" \
      org.opencontainers.image.description="Proton Mail Bridge ${BRIDGE_VERSION}, headless (no Qt), built from source. Unofficial." \
      org.opencontainers.image.version="${BRIDGE_VERSION}" \
      org.opencontainers.image.revision="${BRIDGE_COMMIT}" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"
# Everything Bridge keeps (vault, message cache, gpg key, pass store) is under HOME: one volume.
ENV HOME=/data
USER 8143:8143
VOLUME /data
ENTRYPOINT ["/usr/local/bin/entrypoint"]
CMD ["run"]
