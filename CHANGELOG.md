# Changelog

All notable changes to this repo. Format follows [Keep a Changelog](https://keepachangelog.com/).

This repo has no version numbers of its own. Entries are dated, and each one names the Immich version the stack was running at the time.

## [Unreleased]

Nothing yet. Deferred ideas (Postgres 19, the `/data` mount) are tracked in the README under "Deferred changes".

## 2026-12-23 (Immich v4.0.1)

### Added
- `/cache` mount on `immich-server`: a `server-cache` volume bound to `/mnt/user/appdata_immich/immich/cache`, in both `compose/immich.gpu.yml` and `compose/immich.cpu.yml`. Immich v4 recommends it.
- `CHANGELOG.md` and `CLAUDE.md`.
- README sections: a comparison table against upstream's v4.0.1 compose, post-deploy checks, an update runbook, v3.4.2 to v4.0.x upgrade notes, and deferred changes.
- `cache` folder in `scripts/pre-create-folders.sh`.

### Changed
- Stack upgraded from v3.4.2 to v4.0.0, then v4.0.1 the same day. The live stack had been on v3.4.2 since 2026-11-01 without a matching update to this repo.
- `env/immich.env.example` pins `v4.0.1` and carries the version history.
- `reference/upstream-docker-compose.yml` and `reference/upstream.env.example` refreshed from the upstream v4.0.1 tag (bodies verbatim).
- `scripts/fetch-hwaccel-files.sh` downloads from a release tag (default `v4.0.1`, overridable) instead of `main`, and checks it is run in a project directory instead of `cd`-ing to a hardcoded path.
- README rewritten in the same layout as the other herbiewalker repos. Stale v2.7.5 notes removed.

### Verified
- Migrations finished cleanly, the asset count was unchanged across the jump, and `immich-admin schema-check` reported no drift.
- The `IMMICH_MEDIA_LOCATION` shim still works on v4. The server saw the library under `/usr/src/app/upload`.
- The inlined NVIDIA settings match upstream's `nvenc` and `cuda` definitions at v4.0.1.
- v4.0.0 logged a `plugin_name_uq` duplicate-key error on the `immich-plugin-core` upgrade. Gone on v4.0.1.

## 2026-09-07 (Immich v3.1.0)

### Changed
- Applied the herbiewalker brand marks to the source files.

## 2026-09-05 (Immich v3.1.0)

### Changed
- Bumped from v2.7.5 to v3.1.0.

### Added
- `IMMICH_MEDIA_LOCATION=/usr/src/app/upload` in the env example. Immich v3 moved the in-container media default to `/data`, and this stack still mounts photos at the legacy path.
- README note on the first-boot health stall of the CUDA ML container on the v2.x line, and that ML runs on the GPU.

## 2026-07-01

### Changed
- Restructured into `compose/`, `env/`, `scripts/` and `reference/`.
- Added file-header banners and a stack overview to the README.
- Helper scripts turned into proper `.sh` files.
- Sanitized for the public repo: added `.gitignore` and removed host-specific details.

### Added
- MIT `LICENSE`.

## 2025-10-05 to 2026-06-03 (before the v2.7.5 baseline)

### Added
- First compose file, example env, the pre-create-folders helper and the hwaccel fetch helper (2025-10-05).
- An Unraid-specific compose and example env, refined over many small commits between 2025-11 and 2026-06.
