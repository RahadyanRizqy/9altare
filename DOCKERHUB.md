# 9altare

[![Docker Image Version](https://img.shields.io/docker/v/rahadyanrizqy/9altare?sort=semver)](https://hub.docker.com/r/rahadyanrizqy/9altare)
[![Docker Pulls](https://img.shields.io/docker/pulls/rahadyanrizqy/9altare)](https://hub.docker.com/r/rahadyanrizqy/9altare)
[![Image Size](https://img.shields.io/docker/image-size/rahadyanrizqy/9altare/v1.0.5)](https://hub.docker.com/r/rahadyanrizqy/9altare)

A single Ubuntu 24.04 Docker image that runs **9Router** and the **Headroom AI
proxy** together. Built for servers and VPS hosts that want 9Router (a
multi-provider AI router) plus Headroom context compression without installing
Node.js or Python on the host.

## What is inside

| Component | Description |
|---|---|
| **9Router** | Multi-provider AI router with dashboard and API. Default port `20128`; override with `NINEROUTER_PORT`. |
| **Headroom** | `headroom-ai[proxy]` in the `/opt/headroom` virtualenv, listening on its default port `8787`. |
| Node.js | Node.js 24 LTS (NodeSource) with npm |
| Python | Python 3.12 with `headroom-ai[proxy]` |
| Init | `tini -g` as PID 1, forwarding signals to the whole process group |
| User | Non-root, UID `10001` (`9rh`) |

## Quick start

Copy the example configuration and set a strong password:

```bash
cp .env.example .env
# edit .env: INITIAL_PASSWORD, NINEROUTER_PORT, HEADROOM_HOST_PORT
```

Start the container:

```bash
docker run -d --name 9altare \
  --env-file .env \
  -p 20182:20182 \
  -p 127.0.0.1:18787:8787 \
  -v 9altare-data:/app/data \
  -v 9altare-headroom:/home/9rh/.headroom \
  rahadyanrizqy/9altare:v1.0.5
```

Open the dashboard at `http://localhost:20182` (or your configured
`NINEROUTER_PORT`) and sign in with the `INITIAL_PASSWORD` from `.env`.

Docker Compose:

```bash
cp .env.example .env
docker compose up -d
```

## Environment variables

| Variable | Default | Description |
|---|---|---|
| `INITIAL_PASSWORD` | _(empty)_ | Dashboard login password for the first 9Router login. Required for the first sign-in; once the hash is stored in the data volume, this value is ignored. |
| `NINEROUTER_PORT` | `20128` | 9Router port inside the container. The host mapping must use the same port. |
| `HEADROOM_PORT` | `8787` | Internal Headroom port. Usually left unchanged. |
| `HEADROOM_PROXY_TOKEN` | _(empty)_ | Optional bearer token for Headroom. When empty, publish Headroom only on `127.0.0.1`. |
| `HEADROOM_ENABLED` | `1` | Set to `0` to run 9Router only. |
| `HEADROOM_HOST_PORT` | `18787` | Compose only: host port mapped to the Headroom container port `8787`. |
| `DROP_PRIVILEGES` | `1` | Entrypoint drops from root to UID `10001` (`9rh`). Set to `0` to stay root. The entrypoint probes first and automatically continues as the current user when a sandbox blocks uid/gid changes. |

## Panel / proot sandboxes

The entrypoint probes `setpriv` before dropping privileges. Docker, Podman, and
Kubernetes run the app as the unprivileged UID `10001`. Sandboxes that block
`setresuid`/`setresgid` (for example proot-based game or server panels)
automatically keep the current user, so the image starts there too without
extra flags.

## Persistent volumes

| Volume | Mount | Contents |
|---|---|---|
| `9altare-data` | `/app/data` | 9Router database, password hash, provider configuration, API keys |
| `9altare-headroom` | `/home/9rh/.headroom` | Headroom state, model cache, compression history |

Do not delete the `9altare-data` volume unless you intend to reset the first
login and lose the 9Router configuration.

## Security

- The 9Router dashboard and Headroom proxy do not provide TLS. Use an HTTPS
  reverse proxy, a VPN, or an SSH tunnel for remote access.
- Publish Headroom on the host loopback (`127.0.0.1`) or set
  `HEADROOM_PROXY_TOKEN` before exposing it to a network.
- Change `INITIAL_PASSWORD` before public use. 9Router rejects remote logins
  that still use the default password `123456`.

## Tags

- `v1.0.5` - current release, adds proot/panel sandbox compatibility
- `v1.0.0` - first release
- `latest` - newest tag

## Build from source

```bash
# from the 9altare project directory
podman build -t 9altare:v1.0.5 .
# or
docker build -t 9altare:v1.0.5 .
```

## License

This image only packages third-party applications. 9Router and Headroom are
licensed separately; see their upstream repositories for details.
