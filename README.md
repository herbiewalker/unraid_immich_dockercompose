<div align="center">

# unraid_immich_dockercompose

### Immich on Unraid with Docker Compose: NVIDIA GPU, Postgres + VectorChord, every byte on a share you picked.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Immich](https://img.shields.io/badge/Immich-v4.0.1-4250af)](https://immich.app)
[![Platform](https://img.shields.io/badge/Unraid-7.x-e8a33d?logo=unraid&logoColor=white)](#quickstart)
[![Compose](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)](#the-stack-at-a-glance)
[![GPU](https://img.shields.io/badge/GPU-NVIDIA_CUDA-76B900?logo=nvidia&logoColor=white)](#how-this-differs-from-upstream)

**Status:** live and in daily use. Immich **v4.0.1**, last verified **2026-12-23** on Unraid 7.4.1. See [`CHANGELOG.md`](CHANGELOG.md) for how the stack got here.

</div>

---

## What & why

Compose files for my own [Immich](https://immich.app) photo and video library on Unraid. Immich's official compose file is written for a generic Linux box. Unraid has shares, pools, a cache tier and a Compose Manager plugin, so the files here map the stack onto those.

- 🏠 **A real install, not a demo.** The photo library and the database must survive every change. Nothing in this repo is allowed to put either at risk.
- 🗄️ **Unraid-native storage.** Every volume is a named volume bound to a host path (`driver_opts: type: none, o: bind`), so photos live on the ZFS-backed share and the database, cache and models live on SSD.
- 🎮 **GPU on, and inlined.** NVENC transcoding and CUDA machine learning are configured directly in the compose file. No `extends:` and no extra files to fetch.
- 📌 **Exact versions only.** `IMMICH_VERSION` is pinned to a release, never `release` and never a major-only tag, so a container recreate can't pull a new version with a database migration behind your back.
- 🔒 **Safe for a public repo.** The real `.env`, SQL dumps and diagnostics zips are git-ignored. The example env ships a placeholder password.

## The stack at a glance

Four containers on one internal bridge network (`immich-net`). Only the web UI port is published to the host.

| Service | Container | Role |
|---------|-----------|------|
| `immich-server` | `immich_server` | Web UI and API. Published on host port **2283**. |
| `immich-machine-learning` | `immich_machine_learning` | Smart search, face and object detection. CUDA image on the GPU. |
| `redis` (valkey) | `immich_redis` | Job-queue cache. No published port. Disposable. |
| `database` (postgres) | `immich_postgres` | Postgres 18 + VectorChord. Photo metadata and search vectors. **The important state.** |

## Quickstart

Prerequisites: Unraid with the **Compose Manager** plugin. For the GPU file you also need the **Nvidia Driver** plugin and a supported NVIDIA card.

1. **Create the folders** the volumes bind to: run [`scripts/pre-create-folders.sh`](scripts/pre-create-folders.sh), or see [Pre-create the folders](#pre-create-the-folders-fresh-host-only) below. A bind volume fails to start if its path doesn't exist.
2. **Copy the files** into a Compose Manager project (here: `/boot/config/plugins/compose.manager/projects/immich/`):
   - `compose/immich.gpu.yml` becomes `docker-compose.yml`
   - `env/immich.env.example` becomes `.env`
3. **Edit `.env`.** Set a real `DB_PASSWORD` (letters and digits only) and your `TZ`.
4. **Edit the `device:` paths** in the `volumes:` block at the bottom of the compose file to match your pools.
5. **Start it** from Compose Manager (Compose Up), or with `docker compose up -d` in the project folder.
6. **Check it:**
   ```bash
   docker ps --format 'table {{.Names}}\t{{.Status}}' | grep immich     # all four healthy
   curl -s http://localhost:2283/api/server/version; echo                # {"major":4,...}
   docker exec immich_server immich-admin schema-check                   # "No schema drift detected"
   ```
7. Open `http://<your-unraid-ip>:2283` and create the admin account.

No NVIDIA card? Use `compose/immich.cpu.yml` instead. It is the same stack without the GPU settings and with the `-cuda` suffix dropped from the ML image.

## Repo layout

```
compose/
  immich.gpu.yml        Canonical compose. GPU (NVENC transcode + CUDA ML). Deploy this.
  immich.cpu.yml        CPU-only variant. Fallback for when the GPU driver is unavailable.
env/
  immich.env.example    Copy to .env. TZ, pinned version, DB connection, media-location shim.
scripts/
  pre-create-folders.sh    Creates the Unraid folders the volumes bind to. Run once on a fresh host.
  fetch-hwaccel-files.sh   Pulls upstream hwaccel.*.yml for a given release tag (only if you want `extends:`).
reference/
  upstream-docker-compose.yml   Immich's official compose at v4.0.1, verbatim. For diffing, do not deploy.
  upstream.env.example          Immich's official example .env at v4.0.1, verbatim.
CHANGELOG.md            What changed and when, tagged with the Immich version.
CLAUDE.md               Context and ground rules for working in this repo.
```

> Never committed (see `.gitignore`): the real `.env`, `*.sql` database dumps, and `*.zip` diagnostics snapshots.

## How this differs from upstream

Compared against Immich's own `docker-compose.yml` at tag v4.0.1 (kept in [`reference/`](reference)).

| Area | Upstream v4.0.1 | This stack |
|------|-----------------|------------|
| Photo mount | `${UPLOAD_LOCATION}:/data` | Named volume `immich-photos` bound to the photo share, mounted at `/usr/src/app/upload`, with `IMMICH_MEDIA_LOCATION` pointing there |
| Server cache | `./cache:/cache` | Named volume `server-cache` bound to `/mnt/user/appdata_immich/immich/cache` |
| Server GPU | Commented `extends:` block | NVENC reservation inlined, plus `runtime: nvidia` (required on Unraid) |
| ML image | `immich-machine-learning:${IMMICH_VERSION}` | `...:${IMMICH_VERSION}-cuda`, plus `runtime: nvidia` and a GPU reservation |
| Postgres image | `postgres:19-vectorchord1.5.0` | `postgres:18-vectorchord0.5.3` |
| Postgres data mount | `${DB_DATA_LOCATION}:/var/lib/postgresql/data` | Named volume `postgres-data` bound to appdata, mounted at `/var/lib/postgresql/18/docker` |
| Valkey | `valkey:9` by digest, no volume | `valkey:8-bookworm` by digest, `redis-data` volume |
| Redis healthcheck | `redis-cli ping \| grep -q PONG \|\| exit 1` | `redis-cli ping \|\| exit 1` |
| Network | Default compose network | Fixed bridge `immich-net` (172.19.0.0/16) with static container IPs |
| Version pin | Example env uses the major tag `v4` | Exact patch release |
| Unraid integration | None | Icon, web UI and `folder.view` labels, `net.unraid.docker.managed: composeman` |

The NVIDIA settings match upstream's `nvenc` and `cuda` definitions in `hwaccel.transcoding.yml` and `hwaccel.ml.yml` at v4.0.1.

## Storage layout

Non-standard on purpose. Read this before changing any path.

| Data | Host path | Container path | Lives on |
|------|-----------|----------------|----------|
| Photo library | `/mnt/user/immich/immich/photos` | `/usr/src/app/upload` | The `immich` share: SSD cache, then the mover to a ZFS raidz1 pool (nightly) |
| Postgres | `/mnt/user/appdata_immich/immich/database/postgres` | `/var/lib/postgresql/18/docker` | SSD (cache-only) |
| Redis | `/mnt/user/appdata_immich/immich/database/redis` | `/data` | SSD |
| ML model cache | `/mnt/user/appdata_immich/immich/config` | `/cache` (ML container) | SSD |
| Server cache | `/mnt/user/appdata_immich/immich/cache` | `/cache` (server container) | SSD |

`UPLOAD_LOCATION` is intentionally unset. `IMMICH_MEDIA_LOCATION=/usr/src/app/upload` is set in `.env` so the app reads the library where the compose file mounts it. The server container's `/data` is an empty anonymous volume and is unused. Don't "fix" it. The reasoning is in [`env/immich.env.example`](env/immich.env.example).

## Update runbook

The stack runs under the Compose Manager plugin. Every bump follows the same steps.

1. **Read the release notes.** Check for breaking changes. Immich intends to keep those to major versions, and the server only works with the matching major version.
2. **Update the mobile apps first.** The apps work with the current and the previous major version. The server does not.
3. **Back up. Immich does not support downgrades**, not even a patch release back to the previous one. The way back is restoring a backup, so make one you trust:
   ```bash
   # database dump, taken while the stack is up
   docker exec -t immich_postgres pg_dumpall --clean --if-exists -U postgres \
     > /mnt/user/appdata_immich/immich/immich-db-$(date +%F).sql
   ```
   For a major jump, also take a full stop-the-stack backup (photos, appdata and compose) with the `immich-backup` script from [`unraid-scripts`](https://github.com/herbiewalker/unraid-scripts/tree/main/immich-backup). Immich also writes its own automatic database dumps into the `backups` folder under the media location.
4. **Check the target image exists** for both the server and the ML tag:
   ```bash
   docker manifest inspect ghcr.io/immich-app/immich-server:v4.0.1 >/dev/null && echo ok
   docker manifest inspect ghcr.io/immich-app/immich-machine-learning:v4.0.1-cuda >/dev/null && echo ok
   ```
5. **Bump the pin** (`IMMICH_VERSION` in the project's `.env`), then:
   ```bash
   docker compose pull immich-server immich-machine-learning
   docker compose config -q && docker compose up -d
   ```
6. **Verify.** The version, the asset count against what it was before, and the schema:
   ```bash
   curl -s http://localhost:2283/api/server/version; echo
   docker exec immich_postgres psql -U postgres -d immich -Atc 'select count(*) from asset'
   docker exec immich_server immich-admin schema-check
   docker logs --since 10m immich_server 2>&1 | grep -iE 'error|warn|fail'
   ```
7. **Refresh [`reference/`](reference)** from the new tag, update the version in `env/immich.env.example` and this README, and add a line to [`CHANGELOG.md`](CHANGELOG.md).

### Pre-create the folders (fresh host only)

```bash
mkdir -p /mnt/user/appdata_immich/immich/{config,cache,database/postgres,database/redis}
mkdir -p /mnt/user/immich/immich/photos
```

## Upgrade notes: v3.4.2 to v4.0.x (2026-12-23)

- **Added the `/cache` mount** on `immich-server` (the `server-cache` volume). v4 recommends it. Create the folder first.
- **Postgres stayed on 18 + VectorChord 0.5.3.** Postgres 19 is recommended but optional. See [Deferred changes](#deferred-changes).
- **The first boot of v4.0.0 logged a schema-drift warning** about a missing `geodata_places_pkey` while the place-name table was re-imported. It was gone once the import finished, and `immich-admin schema-check` reported no drift.
- **v4.0.0 logs a `plugin_name_uq` duplicate-key error** when it upgrades the `immich-plugin-core` plugin (2.0.1 to 2.0.2). It is a known upstream bug and harmless. On v4.0.1 the log shows the plugin upgraded and loaded, with no error.
- **The media-location shim still works.** After the v4 upgrade the server still saw the library under `/usr/src/app/upload` and the asset count was unchanged.
- **The CUDA ML container came up healthy** after each bump on v3.1.0 and v4.0.x. On the old v2.x line it could sit `unhealthy` for many minutes on first launch, and a plain `docker restart immich_machine_learning` cleared it. If a future recreate stalls, restart before rebuilding.

## Deferred changes

Optional, and not urgent. Take the usual backup first and do each one as its own change.

**Postgres 18 to 19**
- Optional in v4. Support for Postgres below 18 is planned for deprecation in v5, so 18 is fine until at least then.
- Immich's v4 migration guide describes the move as swapping the `database` image for `ghcr.io/immich-app/postgres:19-vectorchord1.5.0-upgrade` and starting the stack.
- **The mount path differs.** Upstream's v4.0.1 compose mounts the 19 image at `/var/lib/postgresql/data`. This stack mounts Postgres 18 at `/var/lib/postgresql/18/docker`. The guide's image swap is written for the standard layout, so work out what the 19 image does with an existing data directory at this path before running it.
- It converts the data in place, so the way back is restoring from backup.
- Let v4.0.x run for a couple of weeks first.

**Photo mount `/usr/src/app/upload` to `/data`**
- Today the library is mounted at the legacy path and `IMMICH_MEDIA_LOCATION` points the app at it. It works on v4.0.1.
- Upstream's v4 compose mounts `${UPLOAD_LOCATION}:/data` and doesn't use `IMMICH_MEDIA_LOCATION`.
- Not yet checked: how Immich handles the file paths stored in the database if the mount point changes. Read Immich's docs and test against a restored copy before touching the live system.
- Reason to leave it alone for now: it only matters if a future release deprecates the variable.

## Hardening to-do

- Set `DB_PASSWORD` to a strong, unique value. On an existing database that is `ALTER USER ... WITH PASSWORD` **and** the env var, in lockstep (see [`env/immich.env.example`](env/immich.env.example)).
- Immich has no auth gate in front of it. Consider binding port 2283 to a single trusted interface (`<IP>:2283:2283`) instead of all of them.
- Pin the Postgres image by digest (`docker inspect immich_postgres --format '{{index .RepoDigests 0}}'`, then append `@sha256:...` to the tag).

## References

- Immich install on Unraid: <https://docs.immich.app/install/unraid>
- Immich upgrading guide: <https://docs.immich.app/install/upgrading/>
- Immich v4 migration guide: <https://immich.app/blog/v4-migration>
- Upstream compose for the current release: <https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml>
- Compose guide this started from: <https://bmartino1.weebly.com/immich-on-unraid-docker-compose-guide.html>
- Unraid forum thread: <https://forums.unraid.net/topic/193998-guide-immich-docker-setup-docker-compose/#comment-1582198>

## License

MIT. See [`LICENSE`](LICENSE).
