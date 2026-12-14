# 9altare

[![Docker Image Version](https://img.shields.io/docker/v/rahadyanrizqy/9altare?sort=semver)](https://hub.docker.com/r/rahadyanrizqy/9altare)
[![Docker Pulls](https://img.shields.io/docker/pulls/rahadyanrizqy/9altare)](https://hub.docker.com/r/rahadyanrizqy/9altare)

Image Docker berbasis **Ubuntu 24.04** berisi:

- **9Router** versi terbaru (npm `9router`) — dashboard default di port `20128`
  (contoh `.env.example` memakai port `20182`)
- **Headroom AI proxy** (PyPI `headroom-ai[proxy]`) — proxy di port `8787`

Keduanya dijalankan otomatis oleh entrypoint. Data 9Router disimpan di
`/app/data`, state Headroom di `/home/9rh/.headroom`.

## Pull

```bash
docker pull rahadyanrizqy/9altare:v1.0.5
# atau
podman pull docker.io/rahadyanrizqy/9altare:v1.0.5
```

Teks *repository overview* untuk Docker Hub ada di [`DOCKERHUB.md`](DOCKERHUB.md).

## Build

```bash
docker build -t 9altare .
# atau dengan Podman
podman build -t 9altare .
```

Pin versi 9Router tertentu (opsional):

```bash
docker build -t 9altare --build-arg NINE_ROUTER_VERSION=0.6.2 .
```

## Jalankan

Cara paling aman & portabel (named volume). Nilai password dan port diambil
dari `.env.example`:

```bash
cp .env.example .env
docker run -d --name 9altare \
  --env-file .env \
  -p 20182:20182 \
  -p 127.0.0.1:18787:8787 \
  -v 9altare-data:/app/data \
  -v 9altare-headroom:/home/9rh/.headroom \
  rahadyanrizqy/9altare:v1.0.5
```

Atau dengan Docker Compose (otomatis membaca `.env`):

```bash
cp .env.example .env
docker compose up -d --build
```

Atau dengan bind mount:

```bash
docker run -d --name 9altare \
  --env-file .env \
  -p 20182:20182 \
  -p 127.0.0.1:18787:8787 \
  -v "$HOME/.9router:/app/data" \
  -v "$HOME/.headroom:/home/9rh/.headroom" \
  rahadyanrizqy/9altare:v1.0.5
```

Buka dashboard 9Router di `http://localhost:20182` (atau port `NINEROUTER_PORT`
yang dipilih). Password dashboard dan konfigurasi provider tersimpan di volume
`/app/data`.

Jika hanya butuh 9Router (tanpa Headroom proxy):

```bash
docker run -d --name 9altare --env-file .env -p 20182:20182 \
  -v 9altare-data:/app/data \
  -e HEADROOM_ENABLED=0 \
  rahadyanrizqy/9altare:v1.0.5
```

## Environment

| Variable | Default | Keterangan |
|---|---|---|
| `INITIAL_PASSWORD` | _(kosong)_ | Password login dashboard 9Router saat pertama kali (belum ada hash tersimpan). `.env.example` memakai `change-me`. Setelah login sukses hash disimpan di volume `DATA_DIR` dan env ini tidak dipakai lagi |
| `NINEROUTER_PORT` | `20128` | Port 9Router |
| `HEADROOM_PORT` | `8787` | Port Headroom proxy |
| `HEADROOM_HOST` | `0.0.0.0` | Bind address Headroom di dalam container |
| `HEADROOM_ENABLED` | `1` | Set `0` untuk tidak menjalankan Headroom |
| `HEADROOM_PROXY_TOKEN` | _(kosong)_ | Token `Authorization: Bearer ...` untuk Headroom |
| `HEADROOM_ARGS` | _(kosong)_ | Argumen tambahan untuk `headroom proxy` |
| `DATA_DIR` | `/app/data` | Database/config 9Router |
| `DROP_PRIVILEGES` | `1` | Entrypoint root melakukan chown volume lalu turun ke UID `10001` (`9rh`). Entrypoint melakukan probe dulu; kalau sandbox memblokir `setresuid`/`setresgid` (mis. panel berbasis proot), proses otomatis lanjut sebagai user saat ini. Set `0` untuk tetap root |
| `HEADROOM_*` | — | Diteruskan langsung ke Headroom |

> Tanpa `HEADROOM_PROXY_TOKEN`, image mengaktifkan
> `HEADROOM_ALLOW_UNAUTHENTICATED_BIND=1` agar proxy bisa diakses. Publish
> port `8787` ke `127.0.0.1` saja atau set token. Jangan publish `8787` ke
> `0.0.0.0` tanpa token.

## Perintah lain

```bash
# shell interaktif (berjalan sebagai 9rh)
docker run --rm -it --entrypoint bash 9altare

# shell sebagai root
docker run --rm -it -e DROP_PRIVILEGES=0 --entrypoint bash 9altare

# cek versi
docker run --rm --entrypoint 9router 9altare --version
docker run --rm --entrypoint headroom 9altare --version
```

Catatan: `headroom install apply/start` tidak dipakai karena container tidak
menjalankan systemd. Entrypoint menjalankan `headroom proxy` dan `9router`
langsung. Model Kompress Headroom diunduh saat pertama kali dibutuhkan dan
disimpan di `/home/9rh/.headroom/huggingface` (mount volume tersebut agar tidak
perlu unduh ulang).
