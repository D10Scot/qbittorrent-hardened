#!/usr/bin/env bash
# Build libtorrent (static) and qbittorrent-nox with upstream's hardening flags.
set -euo pipefail
export SOURCE_DATE_EPOCH
SOURCE_DATE_EPOCH="$(cat /commit-epoch)"
HARDEN_C="-O2 -fstack-clash-protection -fstack-protector-strong -U_FORTIFY_SOURCE -D_FORTIFY_SOURCE=3 -D_GLIBCXX_ASSERTIONS -ffile-prefix-map=/src=. -ffile-prefix-map=/build=."
HARDEN_LD="-Wl,-z,relro -Wl,-z,now"

cmake -G Ninja -S /src/libtorrent -B /build/lt \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_STANDARD=20 -DCMAKE_INSTALL_PREFIX=/opt/lt -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_C_FLAGS="${HARDEN_C}" -DCMAKE_CXX_FLAGS="${HARDEN_C}" -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DBUILD_SHARED_LIBS=OFF -Dwebtorrent=OFF -Ddeprecated-functions=OFF -Dencryption=ON -Dgnutls=OFF \
  -Dbuild_tests=OFF -Dbuild_examples=OFF -Dbuild_tools=OFF -Dpython-bindings=OFF
cmake --build /build/lt
cmake --install /build/lt

cmake -G Ninja -S /src/qbittorrent -B /build/qbt \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_CXX_STANDARD=20 -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_PREFIX_PATH=/opt/lt \
  -DCMAKE_C_FLAGS="${HARDEN_C}" -DCMAKE_CXX_FLAGS="${HARDEN_C}" -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
  -DCMAKE_EXE_LINKER_FLAGS="-pie ${HARDEN_LD}" \
  -DGUI=OFF -DWEBUI=ON -DPLUGINS=OFF -DTESTING=OFF
cmake --build /build/qbt
DESTDIR=/out/install cmake --install /build/qbt
strip --strip-unneeded /out/install/usr/bin/qbittorrent-nox
test -x /out/install/usr/bin/qbittorrent-nox
/out/install/usr/bin/qbittorrent-nox --version
