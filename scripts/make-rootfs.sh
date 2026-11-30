#!/usr/bin/env bash
# Assemble the runtime root filesystem from what the binary really links against.
#  1. closure = ldd over qbittorrent-nox and the Qt plugins we ship (resolved library paths, no "not found")
#  2. each library path is mapped to its Debian package; packages already in the static base (libc6, libgcc-s1) are skipped
#  3. each package's files are copied, plus its copyright file, plus a dpkg status.d record so scanners see the package
# Library files come from the build image: Qt and the other packages frozen in debs.lock.<arch>, and the packages that
# were already in the pinned dhi.io/buildpack-deps base (libkrb5, libgnutls, libstdc++ ...), which Renovate refreshes by digest.
set -euo pipefail
R=/out/rootfs
D=/out/doc
triplet="$(gcc -dumpmachine)"
plug="/usr/lib/${triplet}/qt6/plugins"
mkdir -p "${R}/usr/bin" "${R}/var/lib/dpkg/status.d" "${R}/usr/share/doc" "${D}/qbittorrent" "${D}/libtorrent" "${D}/boost" /out/vol/config /out/vol/downloads
install -m 0555 /out/install/usr/bin/qbittorrent-nox "${R}/usr/bin/qbittorrent-nox"

elfs=("${R}/usr/bin/qbittorrent-nox" "${plug}/tls/libqopensslbackend.so" "${plug}/sqldrivers/libqsqlite.so")
: > /tmp/libs
for e in "${elfs[@]}"; do
  test -f "${e}" || { echo "make-rootfs: missing ${e}" >&2; exit 1; }
  out="$(ldd "${e}")"
  if printf '%s\n' "${out}" | grep -q 'not found'; then echo "make-rootfs: unresolved libraries for ${e}" >&2; printf '%s\n' "${out}" >&2; exit 1; fi
  printf '%s\n' "${out}" | awk '/=>/ {print $3}' >> /tmp/libs
done
sort -u /tmp/libs -o /tmp/libs

base="/base-status.d"
: > /tmp/pkgs
while read -r lib; do
  real="$(readlink -f "${lib}")"
  p="$( (dpkg-query -S "${real}" 2>/dev/null || dpkg-query -S "${lib}") | head -1 | cut -d: -f1)"
  test -n "${p}" || { echo "make-rootfs: no package owns ${lib}" >&2; exit 1; }
  echo "${p}" >> /tmp/pkgs
done < /tmp/libs
# the Qt plugins' own packages ship with us even though the binary does not link them
printf '%s\n' libqt6network6 libqt6sql6-sqlite >> /tmp/pkgs
sort -u /tmp/pkgs -o /tmp/pkgs

for p in $(cat /tmp/pkgs); do
  if [ -f "${base}/${p}" ]; then
    bv="$(sed -n 's/^Version: //p' "${base}/${p}")"
    cv="$(dpkg-query -W -f='${Version}' "${p}")"
    dpkg --compare-versions "${bv}" ge "${cv}" || { echo "make-rootfs: static base ${p} ${bv} is older than build-stage ${cv} (ABI risk)" >&2; exit 1; }
    echo "make-rootfs: ${p} provided by the static base (${bv})"
    continue
  fi
  echo "make-rootfs: shipping ${p} $(dpkg-query -W -f='${Version}' "${p}")"
  dpkg-query -L "${p}" | while read -r f; do
    case "${f}" in
      /.|/usr|/usr/lib|/usr/share|/usr/share/doc) continue ;;
      */qt6/plugins/networkinformation/*) continue ;;
      /usr/share/man/*|/usr/share/info/*|/usr/share/lintian/*|/usr/share/locale/*|/usr/share/bug/*|/usr/share/doc/*|/usr/share/gdb/*|/usr/share/gcc/*|/usr/lib/tmpfiles.d/*) continue ;;
    esac
    # the static base is usr-merged (/lib -> usr/lib): never create a real /lib, /bin or /sbin directory in the rootfs
    case "${f}" in /lib/*|/lib64/*|/bin/*|/sbin/*) f="/usr${f}" ;; esac
    if [ -d "${f}" ] && [ ! -L "${f}" ]; then continue; fi
    cp -a --parents "${f}" "${R}"
  done
  # only the copyright file of the docs (some doc directories are symlinks to another package's directory, so dereference)
  if [ -f "/usr/share/doc/${p}/copyright" ]; then
    mkdir -p "${R}/usr/share/doc/${p}"
    cp -L "/usr/share/doc/${p}/copyright" "${R}/usr/share/doc/${p}/copyright"
  fi
  dpkg-query -s "${p}" | grep -v '^Conffiles:' > "${R}/var/lib/dpkg/status.d/${p}"
done
test -f "${R}/usr/lib/${triplet}/qt6/plugins/tls/libqopensslbackend.so"
test -f "${R}/usr/lib/${triplet}/qt6/plugins/sqldrivers/libqsqlite.so"

# licence notices: qBittorrent (GPL, OpenSSL exception), libtorrent and its try_signal submodule (BSD-3), Boost headers (BSL-1.0)
cp /src/qbittorrent/COPYING /src/qbittorrent/COPYING.GPLv2 /src/qbittorrent/COPYING.GPLv3 /src/qbittorrent/AUTHORS "${D}/qbittorrent/"
cp /src/libtorrent/LICENSE "${D}/libtorrent/LICENSE"
# libtorrent compiles its deps/try_signal submodule (BSD-3-Clause, Copyright Arvid Norberg) into the shipped library: reproduce its notice
cp /src/libtorrent/deps/try_signal/LICENSE "${D}/libtorrent/try_signal.LICENSE"
for n in qbittorrent/COPYING libtorrent/LICENSE libtorrent/try_signal.LICENSE; do
  test -s "${D}/${n}" || { echo "make-rootfs: licence notice ${n} is missing or empty" >&2; exit 1; }
done
cp /usr/share/doc/libboost1.83-dev/copyright "${D}/boost/copyright" 2>/dev/null || cp "$(ls /usr/share/doc/libboost1.*-dev/copyright | head -1)" "${D}/boost/copyright"
cp /SOURCE-OFFER.txt "${D}/qbittorrent/SOURCE-OFFER.txt"
{
  echo "APP_VERSION=${APP_VERSION}"
  echo "APP_COMMIT=${APP_COMMIT}"
  echo "LIBTORRENT_VERSION=${LIBTORRENT_VERSION}"
  echo "LIBTORRENT_COMMIT=${LIBTORRENT_COMMIT}"
  echo "build-stage packages:"
  dpkg-query -W -f='  ${Package}=${Version}\n' $(cat /tmp/pkgs)
} > "${D}/qbittorrent/BUILD-INFO"
echo "make-rootfs: done"
