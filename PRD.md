# PRD: Image **9altare** (Ubuntu 24.04) untuk 9Router & Headroom Proxy

## 1. Ringkasan Produk
Dokumen ini mendefinisikan spesifikasi *Product Requirements Document* (PRD) untuk membangun satu *image* Docker bernama **`9altare`** berbasis **Ubuntu 24.04** yang menjalankan **9Router** dan **Headroom** (`headroom-ai[proxy]`) secara bersamaan di dalam satu container. Konfigurasi *port* **9Router** dan `INITIAL_PASSWORD` diatur melalui *environment variable* tanpa prompt interaktif, sementara *port* **Headroom** dibiarkan memakai *port* default bawaannya. Nilai contoh untuk `INITIAL_PASSWORD` dan `NINEROUTER_PORT` disediakan di `.env.example`.

## 2. Tujuan & Ruang Lingkup
### Tujuan
* Menyediakan satu *image* Docker Ubuntu 24.04 siap pakai yang sudah memuat runtime/dependensi **9Router** dan **Headroom**.
* Mengatur *port* **9Router** (default `20128`) dan `INITIAL_PASSWORD` langsung melalui *environment variable* tanpa *prompt* terminal.
* Menjaga *port* **Headroom** tetap menggunakan nilai *default* bawaan tanpa opsi konfigurasi *port* kustom.
* Menjalankan **Headroom** dan **9Router** secara otomatis dalam satu container tanpa intervensi manual.

### Di Luar Ruang Lingkup (Out of Scope)
* *Prompt* interaktif di terminal saat startup container.
* Kustomisasi *port* **Headroom** (selalu mengikuti *port* *default* Headroom).
* Manajemen klaster multi-node atau konfigurasi TLS/reverse proxy eksternal di dalam *image*.

## 3. Kebutuhan Teknis & Lingkungan
### Base OS & Sistem Paket
* *Base image*: `ubuntu:24.04`.
* Paket sistem minimal yang wajib terpasang:
  * `ca-certificates`, `curl`, `git`, `gnupg`, `libatomic1`.
  * `python3`, `python3-pip`, `python3-venv`.
  * `tini` sebagai PID 1.

### Runtime & Dependensi Aplikasi
* **Node.js & npm**: Node.js 24 LTS dipasang melalui repositori NodeSource. NodeSource dipakai sebagai pengganti `nvm` agar build image deterministik dan tidak bergantung pada inisialisasi shell interaktif; persyaratan minimum 9Router (`Node >= 20.18.1`) tetap terpenuhi.
* **9Router**: terpasang secara global melalui `npm install -g "9router@latest"` dan dijalankan dengan `9router --host 0.0.0.0 -p <NINEROUTER_PORT> --no-browser --skip-update`.
* **Headroom**: terpasang di virtualenv terisolasi `/opt/headroom` sebagai `headroom-ai[proxy]`, lalu dijalankan langsung sebagai `headroom proxy --host 0.0.0.0 --port 8787` di latar belakang tanpa `systemd`/`headroom install`.
* **User runtime**: proses berjalan sebagai user non-root `9rh` (UID `10001`).

## 4. Environment Variables, Port & Credential
### Daftar Environment Variables
| Variabel | Wajib | Default | Deskripsi |
| :--- | :--- | :--- | :--- |
| `INITIAL_PASSWORD` | Ya (login pertama) | - | Password awal dashboard 9Router yang dibaca langsung dari environment tanpa prompt. Nilai contoh di `.env.example`: `change-me`. |
| `NINEROUTER_PORT` | Tidak | `20128` | Port 9Router di dalam container (`9router -p <NINEROUTER_PORT>`). Nilai contoh di `.env.example`: `20182`. |
| `HEADROOM_PORT` | Tidak | `8787` | Port internal Headroom proxy; nilai default tidak perlu diubah. |
| `HEADROOM_PROXY_TOKEN` | Tidak | _(kosong)_ | Bearer token opsional untuk Headroom proxy. Jika kosong, proxy hanya boleh dipublikasikan ke loopback host. |
| `HEADROOM_ENABLED` | Tidak | `1` | Set `0` untuk menjalankan 9Router saja. |

### Aturan Konfigurasi
* **Sumber Nilai**: `.env.example` menyediakan nilai contoh `INITIAL_PASSWORD=change-me`, `NINEROUTER_PORT=20182`, dan `HEADROOM_HOST_PORT=18787`. Salin ke `.env` lalu gunakan `--env-file .env` atau `docker compose`.
* **Tanpa Prompt**: `docker-entrypoint.sh` tidak meminta input interaktif di terminal; seluruh nilai dibaca langsung dari *environment variable*.
* **9Router Port**: membaca `NINEROUTER_PORT` (default `20128`) dan meneruskannya ke `9router -p "$NINEROUTER_PORT"`.
* **Headroom Port**: default `8787`; *port mapping* host tidak boleh mengekspos Headroom ke publik tanpa `HEADROOM_PROXY_TOKEN`.
* **Initial Password & Persistensi**: `INITIAL_PASSWORD` dipakai 9Router saat login pertama (belum ada hash tersimpan). Setelah login berhasil, hash disimpan di volume `/app/data` dan nilai env tidak dipakai lagi. Data aplikasi dan state Headroom disimpan di volume persisten agar tetap ada saat container dibuat ulang.

## 5. Arsitektur Eksekusi di Dalam Container
1. **Inisialisasi Environment**: entrypoint membaca `NINEROUTER_PORT`, `INITIAL_PASSWORD`, dan variabel Headroom; memberi peringatan jika password kosong atau Headroom terbuka tanpa token.
2. **Menjalankan Headroom**: menyalakan *proxy* Headroom di latar belakang, menunggu port `8787` siap, lalu mencatat PID-nya.
3. **Menjalankan 9Router**: menjalankan `9router -p "$NINEROUTER_PORT"` sebagai proses utama (*foreground* via `exec`) sehingga *lifecycle* container terikat pada 9Router dan log terbaca melalui `docker logs`.
4. **Signal Handling**: `tini -g` sebagai PID 1 meneruskan `SIGTERM`/`SIGINT` ke seluruh *process group*, sehingga 9Router dan Headroom berhenti bersih saat `docker stop`/`podman stop`.

## 6. Kriteria Penerimaan (Acceptance Criteria)
* `docker build -t 9altare .` (atau `podman build -t 9altare .`) berhasil tanpa error pada Ubuntu 24.04 dan memuat `node`, `npm`, `9router`, serta `headroom`.
* Menjalankan container dengan `--env-file .env` (dari `.env.example`) berjalan tanpa prompt interaktif dan mengeksekusi `9router -p 20182`.
* Login dashboard dengan `INITIAL_PASSWORD` dari `.env.example` (`change-me`) berhasil.
* **Headroom** berjalan di *port* *default* `8787` dan **9Router** berjalan pada `NINEROUTER_PORT` di dalam container yang sama.
* Menghentikan container (`docker stop`/`podman stop`) menutup proses anak secara bersih tanpa meninggalkan proses *zombie* atau *error* yang tidak tertangani.
* Setelah container di-restart, password dan konfigurasi tetap berlaku karena tersimpan di volume `/app/data`.

## 7. Deliverables yang Diharapkan dari AI
* `Dockerfile` lengkap berbasis `ubuntu:24.04` dengan `ENV NINEROUTER_PORT=20128`, `ENV INITIAL_PASSWORD=""`, dan image/tag **`9altare:latest`**.
* `docker-entrypoint.sh` non-interaktif (tanpa prompt) yang membaca `NINEROUTER_PORT` dan `INITIAL_PASSWORD`, menjaga *port* **Headroom** tetap *default*, serta menjalankan **Headroom** dan **9Router** secara bersamaan.
* `.env.example` berisi contoh `INITIAL_PASSWORD`, `NINEROUTER_PORT`, dan `HEADROOM_HOST_PORT`.
* `docker-compose.yml` dengan *port mapping* serta *volume* persistensi, plus contoh perintah `docker build`, `docker run --env-file .env`, dan `docker compose up -d --build`.
* README yang menjelaskan build, run, login pertama, persistensi, dan penggantian password.
* **Distribusi Docker Hub**: image dipublikasikan sebagai `docker.io/rahadyanrizqy/9altare:v1.0.5` (plus tag `latest`), dengan *repository overview* di `DOCKERHUB.md` dan tersinkron ke halaman Docker Hub.