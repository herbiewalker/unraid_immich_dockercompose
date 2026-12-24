# Immich on Unraid — docker-compose stack

Docker Compose files for my [Immich](https://immich.app) (self-hosted photo/video
library) stack on Unraid.
This is a **live, in-use install** — the photo library and database must be preserved.

> **TL;DR:** deploy `compose/immich.gpu.yml`, copy `env/immich.env.example`
> to `.env` and set a real `DB_PASSWORD`. Everything else is reference or fallback.

## The stack at a glance

Four containers on one internal bridge network (`immich-net`). Only the web UI
port is published to the host:

| Service | Container | Role |
|---------|-----------|------|
| `immich-server` | `immich_server` | Web UI + API. Published on host port **2283**. |
| `immich-machine-learning` | `immich_machine_learning` | Smart search, face/object detection. Uses the CUDA image on GPU. |
| `redis` (valkey) | `immich_redis` | Ephemeral job-queue cache. No published port; data is throwaway. |
| `database` (postgres) | `immich_postgres` | Postgres 18 + VectorChord — photo metadata and search vectors. **The important state.** |

## Repo layout

```
compose/
  immich.gpu.yml        Canonical / finalized compose — GPU (NVENC transcode + CUDA ML). Deploy this.
  immich.cpu.yml        CPU-only variant (no GPU). Fallback for when the driver is unavailable.
env/
  immich.env.example    Copy to .env — TZ, pinned version, DB connection. Set a real DB_PASSWORD.
scripts/
  pre-create-folders.sh Creates the Unraid share folders the stack bind-mounts. Run once on a fresh host.
  fetch-hwaccel-files.sh Pulls upstream hwaccel.*.yml (only if you prefer `extends:` — already inlined into gpu).
reference/
  upstream-docker-compose.yml  Immich's official compose, unmodified. For diffing only — do not deploy.
  upstream.env.example         Immich's official example .env, unmodified.
```

> Local-only, never committed (see `.gitignore`): the real `.env`, `*-diagnostics-*.zip`
> Unraid diagnostics snapshots, and `*.sql` DB dumps.

## Live stack (verified 2026-12-23, all healthy)

- **Immich:** **v4.0.1** — server + machine-learning; ML uses the `-cuda` image with `runtime: nvidia`. Upgraded from v3.4.2 on 2026-12-23 (v4.0.0 first, then v4.0.1 the same day): migrations finished cleanly, the asset count was unchanged across the jump, and `immich-admin schema-check` reports no drift. The server also gets a `/cache` mount now (`server-cache` volume), which v4 recommends.
- **Postgres:** **PG18** — `postgres:18-vectorchord0.5.3`, data at `/var/lib/postgresql/18/docker`, VectorChord 0.5.3 + pgvector 0.8.1. Already ahead of upstream's example (which still uses PG14).
- **Redis:** `valkey:8-bookworm` (upstream v3.1.0 example uses `valkey:9`; ours keeps 8 for continuity — cache is ephemeral, no migration cost either way).
- **GPU:** NVIDIA RTX 3060 Ti (driver 620.73.04), `nvidia-driver` plugin. GPU services need **`runtime: nvidia`** + the `deploy.reservations.devices` block.

> **`IMMICH_MEDIA_LOCATION` is required from v3.x on, and is still set on v4:** Immich moved the in-container media default from `/usr/src/app/upload` to `/data`. This compose still binds photos to the legacy path, so the `.env` sets `IMMICH_MEDIA_LOCATION=/usr/src/app/upload` as a compatibility shim (see the block in `env/immich.env.example` for the full rationale). Long-term fix is to migrate the compose mount to `/data` and drop the shim — kept as a separate, standalone change for safety.

> **First-boot gotcha (ML `-cuda` image, v2.7.5 only):** on the v2.x line, the CUDA ML container could come up `unhealthy` and refuse all connections (including its own `localhost:3003/ping`) for many minutes on first launch — a plain `docker restart immich_machine_learning` cleared it. **Not seen on v3.1.0 or v4.0.x** — the container came up healthy after each version bump. If a future recreate stalls, restart before rebuilding.

## Storage layout (non-standard — read before changing paths)

| Data | Host path | Pool |
|------|-----------|------|
| Photo library (~425 GB) | `/mnt/user/immich/immich/photos` → container `/usr/src/app/upload` | `immich` share: SSD `cache_immich` → mover → ZFS raidz1 `pool_zfs` (nightly 02:15) |
| Postgres DB | `/mnt/user/appdata_immich/immich/database/postgres` | `cache_immich` SSD (cache-only) |
| Redis | `/mnt/user/appdata_immich/immich/database/redis` | `cache_immich` SSD |
| ML model cache | `/mnt/user/appdata_immich/immich/config` | `cache_immich` SSD |
| Server cache (v4) | `/mnt/user/appdata_immich/immich/cache` → container `/cache` | `cache_immich` SSD |

> `UPLOAD_LOCATION` is intentionally **unset**, and `IMMICH_MEDIA_LOCATION=/usr/src/app/upload` is set in `.env` so the app reads the library where the compose file mounts it. The container's `/data` volume is empty and unused (do not "fix" it).

## Deploy / update runbook

Stack is deployed via the Unraid **Compose Manager** plugin (project dir
`/boot/config/plugins/compose.manager/projects/immich/`).

1. **Back up the database first, every time:**
   ```bash
   docker exec -t immich_postgres pg_dumpall --clean --if-exists -U postgres \
     > /mnt/user/appdata_immich/immich/immich-db-$(date +%F).sql
   ```
2. Copy `compose/immich.gpu.yml` → project `docker-compose.yml`, and `env/immich.env.example` → project `.env` (fill in the real `DB_PASSWORD`).
3. *(Optional)* pin the postgres digest: `docker inspect immich_postgres --format '{{index .RepoDigests 0}}'` and append `@sha256:...` to the image tag.
4. Redeploy (Down → Up / Update Stack). Confirm all four containers are `healthy` via `docker ps`.

### Pre-create the share folders (fresh host only)
Run `scripts/pre-create-folders.sh`, or the equivalent by hand:
```bash
mkdir -p /mnt/user/appdata_immich/immich/{config,cache,database/postgres,database/redis}
mkdir -p /mnt/user/immich/immich/photos
```

For a full backup before a big version jump (photos + appdata + compose, with the stack stopped for consistency), use the `immich-backup` script from [`unraid-scripts`](https://github.com/herbiewalker/unraid-scripts/tree/main/immich-backup). A fresh `pg_dumpall` taken while the stack is still running makes a good second copy.

## Upgrade notes: v3.4.2 → v4.0.x (2026-12-23)

- **Added the `/cache` mount** on `immich-server` (`server-cache` volume bound to `/mnt/user/appdata_immich/immich/cache`). Create the folder first, because bind volumes fail if the path doesn't exist.
- **Postgres stayed on 18 + VectorChord 0.5.3.** The v4 migration guide recommends PG19 but it is optional, so that move is deferred as its own change.
- **First boot of v4.0.0 logged a schema-drift warning** about the missing `geodata_places_pkey` while the place-name table was being re-imported. It was gone afterwards, and `immich-admin schema-check` reported no drift.
- **v4.0.0 logs a `plugin_name_uq` duplicate-key error** when it upgrades `immich-plugin-core` (2.0.1 → 2.0.2). It is a known upstream bug. After the bump to v4.0.1 the log shows the plugin upgraded and loaded with no error.
- **Mobile apps** need to be v3 or v4 to talk to a v4 server.

## Deferred changes (optional, do one at a time)

Neither of these is urgent. Take the usual backup first (`immich-backup` plus a fresh `pg_dumpall`), and do each as its own change.

**Postgres 18 → 19**
- Optional in v4. Support for Postgres below 18 is planned for deprecation in v5, so 18 is not a problem until at least then.
- Per Immich's v4 migration guide: stop the stack, swap the `database` image for `ghcr.io/immich-app/postgres:19-vectorchord1.5.0-upgrade`, start the stack. Afterward you can switch to the image without the `-upgrade` tag.
- Before doing it, confirm what data directory the 19 image expects. This compose mounts the database at `/var/lib/postgresql/18/docker`, and the guide does not say whether that path changes.
- It converts the data in place, so the way back is restoring from backup, not changing a tag.
- Let v4.0.x run for a couple of weeks first.

**Compose mount `/usr/src/app/upload` → `/data`**
- Today the library is mounted at the legacy path and `IMMICH_MEDIA_LOCATION=/usr/src/app/upload` points the app at it. It works on v4.0.1.
- Upstream's v4 example mounts `${UPLOAD_LOCATION}:/data` and does not mention `IMMICH_MEDIA_LOCATION`.
- Not yet checked: how Immich handles the file paths stored in the database if the mount point changes. Read Immich's docs on changing the media location and test against a restored copy before touching the live system.
- Reason to leave it alone for now: it only matters if a future release deprecates the variable.

## Hardening to-do
- Set `DB_PASSWORD` to a strong, unique value — on an existing DB this is `ALTER USER ... WITH PASSWORD` **plus** the env var, in lockstep (see `env/immich.env.example`).
- Immich has no built-in auth gate; consider binding port `2283` to a single trusted interface (LAN or VPN) instead of all (`<IP>:2283:2283`).
- `IMMICH_VERSION` is pinned (currently `v4.0.1`) — bump deliberately after reading release notes + a DB backup.

## References
- Immich Unraid install: https://docs.immich.app/install/unraid
- Immich upgrading guide: https://docs.immich.app/install/upgrading/
- Compose-file guide used as a starting point: https://bmartino1.weebly.com/immich-on-unraid-docker-compose-guide.html
- Unraid forum Q/A thread: https://forums.unraid.net/topic/193998-guide-immich-docker-setup-docker-compose/#comment-1582198

## License

MIT — see [`LICENSE`](LICENSE).
