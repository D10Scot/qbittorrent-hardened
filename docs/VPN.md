# The `-vpn` variant: design and status

Status: not built yet. This repository's first pull request delivers the plain variant only.

Recorded design (V1 of `_notes/qbittorrent-research.md` section 6): the same image content plus a small static helper that creates
the WireGuard interface and installs a default-drop nftables policy before any route comes up, then drops all capabilities.
`NET_ADMIN` would be the only capability added, on the helper's service; qBittorrent runs in the helper's network namespace as
`99:100` with no capabilities. A single non-root container with only `NET_ADMIN` is impossible with Docker, which gives an added
capability to a non-root user only in the bounding set, never in the effective set (sampled on Docker 29.9.3).
