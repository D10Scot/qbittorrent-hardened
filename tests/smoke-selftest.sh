#!/usr/bin/env bash
# Break-checks for tests/smoke.sh. Runs smoke.sh against a fake `docker` and `curl` over a directory standing in for the
# container filesystem. Each case applies one named wrong edit to the fake image and requires smoke.sh to fail with a
# message naming the mechanism. This proves the probes can redden; it does not prove the real image (CI smoke does).
# The child environment is an allowlist: PATH is only the fake bin dir plus a stub dir of coreutils symlinks, so the real
# docker and curl can never be reached.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"; trap 'rm -rf "${work}"' EXIT
bin="${work}/bin"; mkdir -p "${bin}"
for t in bash cat grep sed awk tr mktemp rm mkdir dirname env test head sort; do
  p="$(command -v "${t}")" && ln -s "${p}" "${bin}/${t}"
done
cat > "${bin}/docker" <<'FAKE'
#!/usr/bin/env bash
# fake docker over ${FAKE_FS}; FAKE_MODE injects daemon errors, FAKE_LABEL / FAKE_VERSION set label and binary version
case "$1" in
  inspect)
    case "$*" in
      *Architecture*) echo amd64 ;;
      *Labels*) echo "${FAKE_LABEL}" ;;
    esac ;;
  exec) echo "qBittorrent v${FAKE_VERSION}" ;;
  cp)
    src="${2#*:}"
    case "${src}" in /bin/*|/usr/bin/apt|/usr/bin/dpkg) [ "${FAKE_MODE:-}" = daemon-error ] && { echo "Error response from daemon: No such container: ctr" >&2; exit 1; } ;; esac
    if [ -e "${FAKE_FS}${src}" ]; then cat "${FAKE_FS}${src}"; else echo "Error response from daemon: Could not find the file ${src} in container ctr" >&2; exit 1; fi ;;
  *) echo "fake docker: unexpected $*" >&2; exit 99 ;;
esac
FAKE
# shellcheck disable=SC2016  # the fake curl must expand FAKE_HTTP at run time, not now
printf '#!/usr/bin/env bash\necho "${FAKE_HTTP:-403}"\n' > "${bin}/curl"
chmod +x "${bin}/docker" "${bin}/curl"
[ "$(PATH="${bin}" command -v docker)" = "${bin}/docker" ] || { echo "selftest: fake docker does not resolve first" >&2; exit 1; }

mkfs() { # $1 dir
  local d="$1" t=x86_64-linux-gnu
  rm -rf "${d}"; mkdir -p "${d}/usr/bin" "${d}/usr/lib/${t}/qt6/plugins/tls" "${d}/usr/lib/${t}/qt6/plugins/sqldrivers"
  mkdir -p "${d}/usr/share/doc/qbittorrent" "${d}/usr/share/doc/libtorrent"
  : > "${d}/usr/share/doc/qbittorrent/COPYING"; : > "${d}/usr/share/doc/libtorrent/LICENSE"; : > "${d}/usr/share/doc/libtorrent/try_signal.LICENSE"
  : > "${d}/usr/bin/qbittorrent-nox"; : > "${d}/usr/lib/${t}/qt6/plugins/tls/libqopensslbackend.so"; : > "${d}/usr/lib/${t}/qt6/plugins/sqldrivers/libqsqlite.so"
}
run() { # env assignments as args; prints output, returns smoke.sh status
  env -i PATH="${bin}" HOME="${work}" FAKE_FS="${work}/fs" FAKE_LABEL=release-5.3.1 FAKE_VERSION=5.3.1 IMAGE=img CONTAINER=ctr "$@" bash "${here}/smoke.sh" 2>&1
}
fail=0
expect() { # name, want-status(0|1), want-message-regex, env...
  local name="$1" want="$2" msg="$3"; shift 3
  local out rc=0; out="$(run "$@")" || rc=$?
  if [ "${want}" = 0 ] && [ "${rc}" = 0 ]; then echo "ok   ${name}"; return; fi
  if [ "${want}" = 1 ] && [ "${rc}" != 0 ] && printf '%s' "${out}" | grep -Eq "${msg}"; then echo "ok   ${name} (reddened: $(printf '%s' "${out}" | grep -E "${msg}" | head -1))"; return; fi
  echo "FAIL ${name}: rc=${rc} output: ${out}"; fail=1
}
t=x86_64-linux-gnu
mkfs "${work}/fs";                                   expect "baseline passes" 0 ""
mkfs "${work}/fs"; rm "${work}/fs/usr/lib/${t}/qt6/plugins/tls/libqopensslbackend.so"
                                                     expect "BC-S1 Qt TLS plugin dropped" 1 "Qt TLS backend plugin missing"
mkfs "${work}/fs"; rm "${work}/fs/usr/lib/${t}/qt6/plugins/sqldrivers/libqsqlite.so"
                                                     expect "BC-S2 sqlite driver dropped" 1 "Qt sqlite driver missing"
mkfs "${work}/fs";                                   expect "BC-S3 label differs from binary" 1 "label version .* but binary reports" FAKE_LABEL=release-9.9.9
mkfs "${work}/fs"; mkdir -p "${work}/fs/bin"; : > "${work}/fs/bin/sh"
                                                     expect "BC-S4 /bin/sh present" 1 "/bin/sh exists in the image"
mkfs "${work}/fs"; mkdir -p "${work}/fs/usr/bin"; : > "${work}/fs/usr/bin/dpkg"
                                                     expect "BC-S5 dpkg present" 1 "/usr/bin/dpkg exists in the image"
mkfs "${work}/fs";                                   expect "BC-S6 docker cp daemon error is not 'absent'" 1 "other than absence" FAKE_MODE=daemon-error
mkfs "${work}/fs"; rm "${work}/fs/usr/bin/qbittorrent-nox"
                                                     expect "BC-S7 positive control: binary missing" 1 "probe control"
mkfs "${work}/fs";                                   expect "BC-S8 WebAPI answers 200 unauthenticated" 1 "returned 200, expected 403" FAKE_HTTP=200
mkfs "${work}/fs"; rm "${work}/fs/usr/share/doc/libtorrent/try_signal.LICENSE"
                                                     expect "BC-S9 try_signal licence not shipped" 1 "licence notice .*try_signal.LICENSE missing"
exit "${fail}"
