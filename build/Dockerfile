# Builds Proton Mail Bridge from forks that add the Gmail IMAP extension X-GM-EXT-1
# (X-GM-LABELS for FETCH, STORE and SEARCH). Proton's own source does not have it yet,
# see ProtonMail/gluon#450 and ProtonMail/proton-bridge#521.
#
# The forks are cloned at build time, so rebuild with --no-cache to pick up new commits.
# BRIDGE_REF and GLUON_REF take a branch or tag name.
FROM debian:trixie-slim AS build

ARG BRIDGE_REPO=https://github.com/bolausson/proton-bridge.git
ARG BRIDGE_REF=master
ARG GLUON_REPO=https://github.com/bolausson/gluon.git
ARG GLUON_REF=dev

# Install dependencies
RUN apt-get update && apt-get install -y golang build-essential libsecret-1-dev libfido2-dev libcbor-dev git

# The bridge's go.mod replaces gluon with ../gluon, so both are cloned side by side.
RUN git clone --depth 1 --branch ${GLUON_REF} ${GLUON_REPO} /build/gluon
RUN git clone --depth 1 --branch ${BRIDGE_REF} ${BRIDGE_REPO} /build/proton-bridge

# Build
WORKDIR /build/proton-bridge/
RUN make build-nogui vault-editor

FROM debian:trixie-slim
LABEL org.opencontainers.image.source="https://github.com/bolausson/protonmail-bridge-x-gm-labels" \
      org.opencontainers.image.description="Proton Mail Bridge with the Gmail IMAP extension X-GM-EXT-1 (X-GM-LABELS), built from forks"

EXPOSE 25/tcp
EXPOSE 143/tcp

# Install dependencies and protonmail bridge
RUN apt-get update \
    && apt-get install -y --no-install-recommends socat pass libsecret-1-0 ca-certificates libfido2-1 procps tmux \
    && rm -rf /var/lib/apt/lists/*

# Copy bash scripts
COPY gpgparams entrypoint.sh /protonmail/

# Copy protonmail
COPY --from=build /build/proton-bridge/bridge /protonmail/
COPY --from=build /build/proton-bridge/proton-bridge /protonmail/
COPY --from=build /build/proton-bridge/vault-editor /protonmail/

ENTRYPOINT ["bash", "/protonmail/entrypoint.sh"]
