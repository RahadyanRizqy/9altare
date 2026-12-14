# syntax=docker/dockerfile:1
FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
ARG NODE_MAJOR=24
ARG NINE_ROUTER_VERSION=latest

ENV DEBIAN_FRONTEND=${DEBIAN_FRONTEND} \
    LANG=C.UTF-8 \
    DATA_DIR=/app/data \
    NINEROUTER_PORT=20128 \
    PORT=20128 \
    INITIAL_PASSWORD="" \
    HEADROOM_PORT=8787 \
    HEADROOM_ENABLED=1 \
    HOME=/home/9rh \
    PATH=/opt/headroom/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin

# Base tools + Python for the Headroom proxy + tini as PID 1.
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates \
      curl \
      git \
      gnupg \
      libatomic1 \
      python3 \
      python3-pip \
      python3-venv \
      tini \
    && rm -rf /var/lib/apt/lists/*

# Node.js 24 LTS (9router requires Node >= 20.18.1).
RUN curl -fsSL "https://deb.nodesource.com/setup_${NODE_MAJOR}.x" | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && rm -rf /var/lib/apt/lists/*

# 9router (latest by default, or pin with --build-arg NINE_ROUTER_VERSION=x.y.z).
RUN npm config set fund false \
    && npm config set update-notifier false \
    && npm install -g "9router@${NINE_ROUTER_VERSION}" \
    && npm cache clean --force

# Headroom AI proxy in its own venv (Ubuntu 24.04 is PEP 668 managed).
RUN python3 -m venv /opt/headroom \
    && /opt/headroom/bin/pip install --no-cache-dir --upgrade pip setuptools wheel \
    && /opt/headroom/bin/pip install --no-cache-dir "headroom-ai[proxy]" \
    && ln -sf /opt/headroom/bin/headroom /usr/local/bin/headroom

# Unprivileged runtime user.
RUN useradd --create-home --uid 10001 --shell /bin/bash 9rh \
    && mkdir -p /app/data /home/9rh/.headroom \
    && chown -R 9rh:9rh /app /home/9rh

# Keep downloaded Headroom/Kompress model artifacts inside the persisted state dir.
ENV HF_HOME=/home/9rh/.headroom/huggingface

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh

WORKDIR /app

VOLUME ["/app/data"]
EXPOSE 20128 8787

# -g makes tini forward SIGTERM/SIGINT to the whole process group, so the
# backgrounded Headroom proxy shuts down together with 9Router (PID 1 stays tini).
ENTRYPOINT ["/usr/bin/tini", "-g", "--", "/usr/local/bin/docker-entrypoint.sh"]
CMD []
