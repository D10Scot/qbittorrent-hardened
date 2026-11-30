#!/usr/bin/env bash
# Pin the Debian apt sources (debian, debian-security) of the build stage to the snapshot.debian.org timestamp in
# scripts/debs.snapshot, so every locked Debian version stays installable after Debian moves on (the live archive keeps
# one version per suite). The DHI repository (dhi.io/deb) is not touched: it keeps superseded versions.
# apt still verifies the Debian archive signatures; only the Release "Valid-Until" check is off, because snapshot
# Release files are old by design.
set -euo pipefail
ts="$(tr -d '[:space:]' < /scripts/debs.snapshot)"
printf '%s' "${ts}" | grep -Eq '^[0-9]{8}T[0-9]{6}Z$' || { echo "apt-snapshot: bad timestamp '${ts}' in /scripts/debs.snapshot" >&2; exit 1; }
f=/etc/apt/sources.list.d/debian.sources
test -f "${f}" || { echo "apt-snapshot: ${f} not found" >&2; exit 1; }
sed -i \
  -e "s#^URIs: http://deb.debian.org/debian-security\$#URIs: https://snapshot.debian.org/archive/debian-security/${ts}#" \
  -e "s#^URIs: http://deb.debian.org/debian\$#URIs: https://snapshot.debian.org/archive/debian/${ts}#" "${f}"
n="$(grep -c "^URIs: https://snapshot.debian.org/archive/debian\(-security\)\?/${ts}\$" "${f}" || true)"
[ "${n}" = "2" ] || { echo "apt-snapshot: expected 2 snapshot URIs in ${f}, found ${n}" >&2; cat "${f}" >&2; exit 1; }
printf 'Acquire::Check-Valid-Until "false";\n' > /etc/apt/apt.conf.d/99snapshot
echo "apt-snapshot: Debian sources pinned to ${ts}" >&2
