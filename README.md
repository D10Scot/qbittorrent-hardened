# qbittorrent-hardened

- **Mode:** S (source build)
- **SLSA claim:** Designed for L3, not observed: no image has been published and verified yet.
- **Image:** `ghcr.io/d10scot/qbittorrent`

Hardened, source-built packaging of [qBittorrent](https://github.com/qbittorrent/qBittorrent) (`qbittorrent-nox`), built by the
central pipeline in [D10Scot/hardened-images](https://github.com/D10Scot/hardened-images). qBittorrent and libtorrent are built
from pinned, verified sources (the qBittorrent release tag's GPG signature is checked against a committed maintainer key).
Runs as `99:100` on a read-only root filesystem with all capabilities dropped, on a DHI static glibc base with no shell and no
package manager.

Status: the plain variant is in this repository now. The `-vpn` variant (WireGuard plus a fail-closed kill-switch) is not yet
built; see [docs/VPN.md](docs/VPN.md) for the design and what is open.

## Run

```bash
docker run -d --name qbittorrent \
  --read-only \
  -v qbittorrent-config:/config \
  -v qbittorrent-downloads:/downloads \
  --tmpfs /tmp:size=256m,mode=1777 \
  --cap-drop ALL \
  --security-opt no-new-privileges=true \
  --user 99:100 \
  -e QBT_CONFIRM_LEGAL_NOTICE=1 \
  -p 127.0.0.1:8080:8080 -p 6881:6881 -p 6881:6881/udp \
  ghcr.io/d10scot/qbittorrent:latest
```

Pin by digest in production. Verify before running: [docs/VERIFY.md](docs/VERIFY.md).

### Two instances (D7)

Instances are independent: give each its own profile volume, downloads path and ports. Nothing in the image is global.

```yaml
services:
  qbittorrent:
    image: ghcr.io/d10scot/qbittorrent@sha256:<digest>
    user: "99:100"
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges=true"]
    tmpfs: ["/tmp:size=256m,mode=1777"]
    environment: { QBT_CONFIRM_LEGAL_NOTICE: "1", QBT_WEBUI_PORT: "8080", QBT_TORRENTING_PORT: "6881" }
    volumes: ["/mnt/user/appdata/qbittorrent:/config", "/mnt/user/downloads:/downloads"]
    ports: ["8080:8080", "6881:6881", "6881:6881/udp"]
  qbittorrent2:
    image: ghcr.io/d10scot/qbittorrent@sha256:<digest>
    user: "99:100"
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges=true"]
    tmpfs: ["/tmp:size=256m,mode=1777"]
    environment: { QBT_CONFIRM_LEGAL_NOTICE: "1", QBT_WEBUI_PORT: "8081", QBT_TORRENTING_PORT: "6882" }
    volumes: ["/mnt/user/appdata/qbittorrent2:/config", "/mnt/user/downloads2:/downloads"]
    ports: ["8081:8081", "6882:6882", "6882:6882/udp"]
```

## Differences from `qbittorrentofficial/qbittorrent-nox` and hotio

- Configuration is native `QBT_` environment variables (`QBT_WEBUI_PORT`, `QBT_TORRENTING_PORT`, `QBT_PROFILE`, ...). The official
  image's `QBT_LEGAL_NOTICE=confirm` was a shell-entrypoint feature: use `QBT_CONFIRM_LEGAL_NOTICE=1`. `PUID`/`PGID`/`UMASK` do not
  exist (no shell): use `user:`; the umask is the process default.
- The profile is `/config` (`QBT_PROFILE=/config`), so settings live at `/config/qBittorrent/config/qBittorrent.conf`, the same layout as
  the official image. The default save path is `/config/qBittorrent/downloads` until you set `/downloads` in the WebUI (existing
  configuration keeps its value). hotio profile layouts differ: check the directory before pointing a volume at it.
- No Python, so **in-app search is unavailable**. The Lua plugin engine is off (`-DPLUGINS=OFF`) and libtorrent's WebTorrent stack is off.
- "Run external program on completion" has nothing to run (no shell, no binaries); use the WebAPI or a sidecar.
- `--read-only` works; writable paths are `/config`, `/downloads` and a `/tmp` tmpfs (magnet metadata and temporary files).
- First start prints a temporary WebUI password to the log (qBittorrent 4.6.1+); set your own in the WebUI.
- No `HEALTHCHECK`: the binary has no probe mode (see [docs/known-defects.md](docs/known-defects.md)).

## How patches arrive

Renovate (shared preset `renovate/image.json`) opens pull requests for the DHI base digests, `APP_VERSION`/`APP_COMMIT` (qBittorrent),
`LIBTORRENT_VERSION`/`LIBTORRENT_COMMIT` (libtorrent 2.1.x) and GitHub Actions after a 7-day minimum release age. Base digest and
qBittorrent patch bumps automerge once the required checks are green; libtorrent bumps (the central preset has no rule for that
dependency type yet, KD-009), minor, major and Action bumps wait for manual review. A weekly rebuild and
rescan covers the gaps. Debian-sourced libraries (Qt 6) are frozen in `debs.lock.<arch>` against a `snapshot.debian.org` timestamp and are
patched by the CI lock refresh (`refresh-lock.yml`, written, not yet observed; until then by hand): see KD-004 in [docs/known-defects.md](docs/known-defects.md).

## Licence and source

The packaging in this repository is GPL-3.0-or-later ([LICENSE](LICENSE)), matching the upstream binary distribution.

Upstream [qBittorrent](https://github.com/qbittorrent/qBittorrent) source is GPL-2.0-or-later and its **binary distribution is
GPL-3.0-or-later** (it contains GPLv3 assets), both with an OpenSSL linking exception. This image redistributes that binary, so the
GPL obligations apply: the licence texts and AUTHORS ship at `/usr/share/doc/qbittorrent/`, and the Corresponding Source is offered in
`/usr/share/doc/qbittorrent/SOURCE-OFFER.txt` (exact upstream commits, the build recipe in this repository, and a written offer).
libtorrent (BSD-3-Clause, `/usr/share/doc/libtorrent/LICENSE`) and its compiled-in `try_signal` submodule (BSD-3-Clause, `/usr/share/doc/libtorrent/try_signal.LICENSE`), Boost headers (BSL-1.0, `/usr/share/doc/boost/copyright`) and the
Debian libraries including Qt 6 (LGPL-3.0, dynamically linked; `/usr/share/doc/<package>/copyright`) keep their own notices.
