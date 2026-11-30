#!/usr/bin/env bash
# Extra probes run by the central smoke job after the readiness check (env: IMAGE, CONTAINER, PORTS).
set -euo pipefail

want="$(docker inspect -f '{{index .Config.Labels "org.opencontainers.image.version"}}' "${IMAGE}")"
want="${want#release-}"
got="$(docker exec "${CONTAINER}" /usr/bin/qbittorrent-nox --version)"
case "${got}" in
  *"v${want}"*) echo "smoke.sh: ok: binary reports ${got}" ;;
  *) echo "smoke.sh: FAIL: label version ${want} but binary reports '${got}'" >&2; exit 1 ;;
esac

arch="$(docker inspect -f '{{.Architecture}}' "${IMAGE}")"
case "${arch}" in amd64) tr=x86_64-linux-gnu ;; arm64) tr=aarch64-linux-gnu ;; *) echo "smoke.sh: unknown arch ${arch}" >&2; exit 1 ;; esac
# Qt needs its OpenSSL TLS backend plugin for https trackers and RSS; without it TLS fails silently.
docker cp "${CONTAINER}:/usr/lib/${tr}/qt6/plugins/tls/libqopensslbackend.so" - > /dev/null \
  || { echo "smoke.sh: FAIL: Qt TLS backend plugin missing" >&2; exit 1; }
docker cp "${CONTAINER}:/usr/lib/${tr}/qt6/plugins/sqldrivers/libqsqlite.so" - > /dev/null \
  || { echo "smoke.sh: FAIL: Qt sqlite driver missing" >&2; exit 1; }
echo "smoke.sh: ok: Qt TLS and sqlite plugins present"

# No shell and no package manager in the image (STANDARD 9.1). "Absent" means the daemon says "Could not find the file";
# any other docker cp failure (container gone, daemon error) fails the probe instead of passing as "absent", and a
# positive control proves docker cp can see a file that must exist.
docker cp "${CONTAINER}:/usr/bin/qbittorrent-nox" - > /dev/null \
  || { echo "smoke.sh: FAIL: probe control: docker cp cannot read /usr/bin/qbittorrent-nox, so absence probes prove nothing" >&2; exit 1; }
for f in /bin/sh /bin/bash /usr/bin/apt /usr/bin/dpkg; do
  if err="$(docker cp "${CONTAINER}:${f}" - 2>&1 > /dev/null)"; then
    echo "smoke.sh: FAIL: ${f} exists in the image" >&2; exit 1
  fi
  case "${err}" in
    *"Could not find the file"*) ;;
    *) echo "smoke.sh: FAIL: probing ${f} failed for a reason other than absence: ${err}" >&2; exit 1 ;;
  esac
done
echo "smoke.sh: ok: no shell or package manager"

# The WebUI answers with the login page unauthenticated, and the WebAPI refuses unauthenticated requests.
code="$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/api/v2/app/version)"
test "${code}" = "403" || { echo "smoke.sh: FAIL: unauthenticated /api/v2/app/version returned ${code}, expected 403" >&2; exit 1; }
echo "smoke.sh: ok: WebAPI refuses unauthenticated requests"

# Licence notices of what is compiled in (BSD-3 requires the notice in binary redistributions).
for f in /usr/share/doc/qbittorrent/COPYING /usr/share/doc/libtorrent/LICENSE /usr/share/doc/libtorrent/try_signal.LICENSE; do
  docker cp "${CONTAINER}:${f}" - > /dev/null || { echo "smoke.sh: FAIL: licence notice ${f} missing from the image" >&2; exit 1; }
done
echo "smoke.sh: ok: licence notices present"
