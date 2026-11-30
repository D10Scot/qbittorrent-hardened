#!/usr/bin/env bash
# Runs inside the pinned build image (see scripts/update-debs.sh). Prints one "name=version sha256" line per package
# apt would download for scripts/debs.top.
set -euo pipefail
/scripts/apt-snapshot.sh
rm -f /var/cache/apt/archives/*.deb
apt-get update >&2
# shellcheck disable=SC2046
apt-get install -y --no-install-recommends --download-only $(awk '!/^#/ && NF' /scripts/debs.top) >&2
for f in /var/cache/apt/archives/*.deb; do
  echo "$(dpkg-deb -f "${f}" Package)=$(dpkg-deb -f "${f}" Version) $(sha256sum "${f}" | awk '{print $1}')"
done | sort
