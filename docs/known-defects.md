# Known defects

## Upstream defects carried

| ID | Defect | Evidence (file:line or run URL) | Impact | Status | Since |
| --- | --- | --- | --- | --- | --- |
| UD-001 | libtorrent publishes memory-safety fixes without CVE ids and its tags are unsigned. Scanners cannot see libtorrent, Boost or qBittorrent in the image (they are not dpkg packages). | libtorrent 2.1.3 ChangeLog (use-after-free, out-of-bounds write); `_notes/qbittorrent-research.md` section 3 | The CVE gate cannot flag them. Patches arrive only through version bumps. | open (upstream); mitigated by Renovate bumping `LIBTORRENT_*` (patch automerge) | 2026-11-30 |
| UD-002 | Qt's Network module links libproxy, which pulls libcurl, gnutls, krb5, libldap and libssh2 into the dynamic closure (Debian packaging). qBittorrent does not use the system proxy path. | `docker run ... ldd libQt6Network.so.6` on the build base (2026-11-30) | Roughly 45 Debian packages ship where about 15 would do; each is a possible fixable-HIGH finding. | open; fix would be a source-built Qt without libproxy (scanner-blind, rejected as the default) | 2026-11-30 |
| KD-001 | No `HEALTHCHECK`: STANDARD 9.1 says SHOULD use the app binary, but `qbittorrent-nox` has no probe mode. | `_notes/qbittorrent-research.md` section 5 | Orchestrators cannot see liveness from the image alone; smoke probes `GET /` on 8080. | accepted | 2026-11-30 |
| KD-002 | Renovate preset reference and the caller `# vX.Y.Z` comment use `v0.0.0`: the central repo has no release tag yet and its PR is not merged. Workflows are pinned to central PR-branch head `95b140a1f87e5d61e8f87c9a2d9cecb8a5322592`, not a commit on central `main`, so lint check C03 (online) fails. | `.github/workflows/*.yml`, `renovate.json` | Renovate cannot resolve the preset until central is merged and tagged; repin then. | open, blocked on central PR | 2026-11-30 |
| KD-003 | Image tags will read `release-5.3.1`, `release-5.3.1-<sha>`, `latest`: the central `resolve` strips only a leading `v`. | `hardened-images/scripts/resolve.py` (`tagver`) | Cosmetic; `latest` and digests are unaffected. | open (central) | 2026-11-30 |
| KD-004 | Debian/DHI packages are frozen in `debs.lock.<arch>`, which Renovate does not update. A fixable HIGH/CRITICAL in one of them fails the scan gate (or the weekly rescan opens a `cve` issue); the fix is `scripts/update-debs.sh`, then a reviewed PR. | `scripts/update-debs.sh`, `scripts/install-debs.sh` | Debian security fixes need a human-reviewed lock bump; they do not arrive on their own. | open | 2026-11-30 |
| KD-005 | GPLv3 section 6 source offer: the central pipeline has no source-artifact path. The offer is a written offer shipped in the image (`/usr/share/doc/qbittorrent/SOURCE-OFFER.txt`) plus exact pinned upstream commits, not a mirrored source archive. | `SOURCE-OFFER.txt` | Source remains available only while upstream GitHub and Debian snapshot keep the pinned commits and packages. | open; follow-up is a release-asset source archive | 2026-11-30 |
| KD-006 | Unobserved: that the Qt TLS plugin makes HTTPS trackers work end to end (smoke checks the plugin file is present, not a live TLS handshake). | `tests/smoke.sh` | A broken plugin load would fail silently at runtime. | open | 2026-11-30 |
| KD-007 | Grype's binary classifier reports krb5 CVE-2025-24528 (High, fix 1.22) from the bare version string of the Debian-patched libkrb5; Debian trixie-security 1.21.3-5+deb13u2 is marked fixed. Recorded as an expiring exception in `.trivyignore.yaml` and `.grype.yaml` (expires 2027-02-01) **for human review in the PR; not self-approved**. | first PR scan run (Grype table: krb5 1.21.3, type binary); https://security-tracker.debian.org/tracker/CVE-2025-24528 | None expected: kadmind is not in the image. | open, pending review | 2026-11-30 |

## Deviations from STANDARD.md

None. `hardening.yaml` `exceptions` is empty. The items above marked KD are known gaps and unobserved claims, not exceptions to a checked rule.

| ID | Defect | Evidence (file:line or run URL) | Impact | Status | Since |
| --- | --- | --- | --- | --- | --- |
