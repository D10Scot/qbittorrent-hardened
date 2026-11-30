# syntax=docker/dockerfile:1@sha256:572cebbc2b15e6f84c077742952674889cb63cd5e9b80abdffcbe587b6f19183
# renovate: datasource=github-tags depName=qbittorrent/qBittorrent versioning=regex:^release-(?<major>\d+)\.(?<minor>\d+)\.(?<patch>\d+)$
ARG APP_VERSION=release-5.3.1
ARG APP_COMMIT=f3cfbccd42dc07e7aa174b525f6d6dfd2d0595a0
# renovate: datasource=github-tags depName=arvidn/libtorrent versioning=regex:^v(?<major>2)\.(?<minor>1)\.(?<patch>\d+)$
ARG LIBTORRENT_VERSION=v2.1.3
ARG LIBTORRENT_COMMIT=87b77c039e98200e0e7625ddc5bdc55b44c7f2c1

# Build stage: DHI buildpack-deps (gcc 14, git, openssl and zlib headers). cmake, Qt6 and Boost headers come from the
# signed Debian (snapshot.debian.org at the scripts/debs.snapshot timestamp) and DHI apt repositories, frozen by hash in
# debs.lock.<arch> (scripts/install-debs.sh).
FROM dhi.io/buildpack-deps:trixie-dev@sha256:34f82081f80fa4dc36d700d90c618f9c2095fe9e68b2ec5f6a7f41347573469e AS build
ARG APP_VERSION
ARG APP_COMMIT
ARG LIBTORRENT_VERSION
ARG LIBTORRENT_COMMIT
COPY scripts/ /scripts/
COPY debs.lock.amd64 debs.lock.arm64 /scripts/
COPY keys/ /keys/
COPY SOURCE-OFFER.txt /SOURCE-OFFER.txt
# Which packages the static runtime base already provides (libc6, libgcc-s1, ...): those are not shipped twice.
COPY --from=dhi.io/static:20250419-glibc-debian13@sha256:6bb8c68c03c10c1685f2aa349a01fec1d50c566b6feb1431f2dbefdde971f172 /var/lib/dpkg/status.d/ /base-status.d/
RUN /scripts/install-debs.sh
RUN /scripts/fetch-sources.sh
RUN /scripts/build.sh
RUN /scripts/make-rootfs.sh

FROM dhi.io/static:20250419-glibc-debian13@sha256:6bb8c68c03c10c1685f2aa349a01fec1d50c566b6feb1431f2dbefdde971f172
ARG APP_VERSION
ARG APP_COMMIT
ARG LIBTORRENT_VERSION
LABEL org.opencontainers.image.source="https://github.com/D10Scot/qbittorrent-hardened" \
      org.opencontainers.image.title="qbittorrent" \
      org.opencontainers.image.licenses="GPL-3.0-or-later" \
      org.opencontainers.image.version="${APP_VERSION}" \
      org.opencontainers.image.revision="${APP_COMMIT}"
COPY --from=build /out/rootfs/ /
COPY --from=build --chown=99:100 /out/vol/ /
COPY --from=build /out/doc/ /usr/share/doc/
USER 99:100
ENV HOME=/tmp \
    TZ=UTC \
    QBT_PROFILE=/config \
    QBT_WEBUI_PORT=8080 \
    QBT_TORRENTING_PORT=6881
EXPOSE 8080 6881
ENTRYPOINT ["/usr/bin/qbittorrent-nox"]
