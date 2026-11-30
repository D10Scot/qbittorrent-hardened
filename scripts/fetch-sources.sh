#!/usr/bin/env bash
# Fetch the pinned upstream sources and fail unless they are exactly what the Dockerfile pins.
#  - qBittorrent: the release tag must carry a valid GPG signature from the pinned maintainer key (the key file is
#    committed here, not taken from the tree being verified) and must resolve to APP_COMMIT.
#  - libtorrent: upstream tags are lightweight and unsigned, so the tag must resolve to LIBTORRENT_COMMIT.
set -euo pipefail
: "${APP_VERSION:?}" "${APP_COMMIT:?}" "${LIBTORRENT_VERSION:?}" "${LIBTORRENT_COMMIT:?}"
SIGNER_FPR="D8F3DA77AAC6741053599C136E4A2D025B7CC9A2"

export GNUPGHOME
GNUPGHOME="$(mktemp -d)"
chmod 700 "${GNUPGHOME}"
gpg --batch --quiet --import /keys/qbittorrent-release.asc
have="$(gpg --batch --with-colons --list-keys | awk -F: '/^fpr/ {print $10; exit}')"
test "${have}" = "${SIGNER_FPR}" || { echo "fetch-sources: keyring primary key ${have} != pinned ${SIGNER_FPR}" >&2; exit 1; }

git clone --quiet --depth 1 --branch "${APP_VERSION}" https://github.com/qbittorrent/qBittorrent.git /src/qbittorrent
cd /src/qbittorrent
test "$(git cat-file -t "refs/tags/${APP_VERSION}")" = "tag" || { echo "fetch-sources: ${APP_VERSION} is not an annotated tag" >&2; exit 1; }
status="$(git verify-tag --raw "${APP_VERSION}" 2>&1 || true)"
printf '%s\n' "${status}" | grep -q '^\[GNUPG:\] GOODSIG ' || { echo "fetch-sources: no GOODSIG on tag ${APP_VERSION}" >&2; printf '%s\n' "${status}" >&2; exit 1; }
printf '%s\n' "${status}" | grep -Eq '^\[GNUPG:\] (BADSIG|ERRSIG|EXPSIG|EXPKEYSIG|REVKEYSIG)' && { echo "fetch-sources: bad signature state on tag ${APP_VERSION}" >&2; printf '%s\n' "${status}" >&2; exit 1; }
primary="$(printf '%s\n' "${status}" | awk '/^\[GNUPG:\] VALIDSIG / {print $NF}')"
test "${primary}" = "${SIGNER_FPR}" || { echo "fetch-sources: tag signed by ${primary:-nobody}, pinned ${SIGNER_FPR}" >&2; exit 1; }
test "$(git rev-parse 'HEAD^{commit}')" = "${APP_COMMIT}" || { echo "fetch-sources: ${APP_VERSION} resolves to $(git rev-parse HEAD), not ${APP_COMMIT}" >&2; exit 1; }
git show -s --format=%ct HEAD > /commit-epoch

git clone --quiet --depth 1 --branch "${LIBTORRENT_VERSION}" https://github.com/arvidn/libtorrent.git /src/libtorrent
cd /src/libtorrent
test "$(git rev-parse HEAD)" = "${LIBTORRENT_COMMIT}" || { echo "fetch-sources: ${LIBTORRENT_VERSION} resolves to $(git rev-parse HEAD), not ${LIBTORRENT_COMMIT}" >&2; exit 1; }
# the only submodule the build needs (webtorrent, tests and the gnutls option are off); its commit is pinned by the superproject tree
git submodule update --init --depth 1 deps/try_signal
echo "fetch-sources: ok (qBittorrent ${APP_VERSION} signed by ${SIGNER_FPR}, libtorrent ${LIBTORRENT_VERSION})"
