# SLSA statement

- **Mode:** S (source build) for the plain variant, the only variant in this repository so far (the `-vpn` variant is not built yet, see docs/VPN.md). Upstream is public GPL source; DHI has no qBittorrent, Qt, libtorrent or
  WireGuard-tools image (Mode W impossible, `dhi.io` returned 404 for each on 2026-11-30); Mode R would trust either the official
  image (unpinned base, unchecked Boost download, attestation over a `docker save` tarball rather than the pushed digest, root +
  `doas` + shell in the runtime) or third-party static binaries (no scannable Qt/OpenSSL/zlib/libtorrent).
- **SLSA claim:** Designed for L3, not observed: no image has been published and verified yet.
  Publishing runs only from `main`, so nothing is observable until the first pull request merges.
- **Upstream assurance:**
  - qBittorrent release tags are GPG-signed annotated tags. The build verifies the signature against the maintainer key committed in
    `keys/qbittorrent-release.asc` (fingerprint `D8F3DA77AAC6741053599C136E4A2D025B7CC9A2`, the key committed upstream and listed on
    the maintainer's GitHub account) and fails unless the tag resolves to `APP_COMMIT`. Upstream makes no SLSA claim.
  - libtorrent tags are lightweight and unsigned: source integrity is "pinned commit" (`LIBTORRENT_COMMIT`) only. Its one needed
    submodule (`deps/try_signal`) is pinned by the superproject tree.
  - DHI bases are checked on every build against their SLSA Build L3 provenance and verification summary (`verify-bases` job summary).
  - Qt 6, cmake, Boost headers and the other Debian packages come from the signed Debian archive and the DHI Debian repository
    (apt verifies the archive signatures); their exact versions and sha256 hashes are frozen in `debs.lock.<arch>` and checked on every build.
- **Why not a higher mode:** Mode S is the highest available (see above).
- **Deviations:** see [known-defects.md](known-defects.md).

Signing and attestation happen only inside `D10Scot/hardened-images/.github/workflows/publish-image.yml`,
on GitHub-hosted runners, keyless via GitHub OIDC. This repository can influence the build only
through the declared inputs of that workflow.
