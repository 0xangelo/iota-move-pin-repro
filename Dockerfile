# Fully isolated reproduction: a clean OS, a freshly downloaded STOCK `iota`
# release binary (no build, no auth), clean git config, and an empty MOVE_HOME.
# Nothing from the reporter's machine or monorepo is involved, so a reproduction
# here rules out local-environment artifacts.
FROM ubuntu:24.04

ARG IOTA_VERSION=v1.27.0-rc
ARG IOTA_ASSET=iota-v1.27.0-rc-linux-x86_64.tgz

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git \
    && rm -rf /var/lib/apt/lists/*

# Stock IOTA CLI, straight from the official GitHub release.
RUN curl -fsSL -o /tmp/iota.tgz \
      "https://github.com/iotaledger/iota/releases/download/${IOTA_VERSION}/${IOTA_ASSET}" \
    && tar -xzf /tmp/iota.tgz -C /usr/local/bin ./iota \
    && rm /tmp/iota.tgz \
    && iota --version

WORKDIR /repro
COPY pkg ./pkg
COPY reproduce.sh ./reproduce.sh
RUN chmod +x reproduce.sh

# Container-local, empty MOVE_HOME → the toolchain must clone fresh (cold cache).
ENV MOVE_HOME=/root/.move-repro
ENTRYPOINT ["./reproduce.sh"]
