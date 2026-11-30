#!/usr/bin/env bash
# Install exactly the frozen package set from debs.lock.<arch>: apt resolves and verifies signatures (Debian and DHI
# archive keys); then the sha256 set of what apt downloaded must equal the lock, or the build fails.
set -euo pipefail
arch="$(dpkg --print-architecture)"
lock="/scripts/debs.lock.${arch}"
test -s "${lock}" || { echo "install-debs: missing ${lock}" >&2; exit 1; }
pkgs="$(awk '!/^#/ && NF {print $1}' "${lock}" | tr '\n' ' ')"
/scripts/apt-snapshot.sh
rm -f /var/cache/apt/archives/*.deb
apt-get update
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends --download-only ${pkgs}
got="$(cd /var/cache/apt/archives && sha256sum ./*.deb | awk '{print $1}' | sort)"
want="$(awk '!/^#/ && NF {print $2}' "${lock}" | sort)"
if [ "${got}" != "${want}" ]; then
  echo "install-debs: downloaded package hashes differ from ${lock} (re-run scripts/update-debs.sh after review):" >&2
  diff <(printf '%s\n' "${want}") <(printf '%s\n' "${got}") >&2 || true
  exit 1
fi
# shellcheck disable=SC2086
apt-get install -y --no-install-recommends ${pkgs}
rm -rf /var/lib/apt/lists/*
