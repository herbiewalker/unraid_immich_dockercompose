#!/bin/bash
# ╭──────────────────────────────────────────────────────────────────╮
# │  ┌●───●───●───●───●───●───●───●───●───●───●───●───●───●───●───┐  │
# │  │                                                            │  │
# │  ●   ██╗  ██╗    ██╗    ██╗                                   ●  │
# │  │   ██║  ██║    ██║    ██║           herbiewalker            │  │
# │  │   ███████║    ██║ █╗ ██║──●──●──●──┐                       │  │
# │  │   ██╔══██║    ██║███╗██║           │                       │  │
# │  ●   ██║  ██║    ╚███╔███╔╝           ●───⏣  code · tools     ●  │
# │  │   ╚═╝  ╚═╝     ╚══╝╚══╝                    homelab         │  │
# │  │                                                            │  │
# │  └●───●───●───●───●───●───●───●───●───●───●───●───●───●───●───┘  │
# ╰──────────────────────────────────────────────────────────────────╯
# Fetch Immich's upstream hardware-acceleration compose fragments.
#
# You usually do NOT need these: compose/immich.gpu.yml already INLINES
# the NVIDIA settings, so there is nothing to `extends:` from. Keep this only if
# you'd rather use upstream's `extends:` approach with hwaccel.*.yml instead.
#
# Run it from your Compose Manager project directory:
#   cd /boot/config/plugins/compose.manager/projects/immich
#   bash fetch-hwaccel-files.sh            # uses the tag pinned below
#   bash fetch-hwaccel-files.sh v4.0.2     # or pass the release you run
#
# The files are fetched from a release TAG, not from `main`. Upstream warns that
# main may not be compatible with the latest release.

TAG="${1:-v4.0.1}"

[ -f docker-compose.yml ] || { echo "No docker-compose.yml here. cd to your Compose Manager project directory first."; exit 1; }

wget "https://raw.githubusercontent.com/immich-app/immich/${TAG}/docker/hwaccel.ml.yml"
wget "https://raw.githubusercontent.com/immich-app/immich/${TAG}/docker/hwaccel.transcoding.yml"

# ⏣ HW ⏣ · code · tools · homelab · ⏣ HW ⏣
