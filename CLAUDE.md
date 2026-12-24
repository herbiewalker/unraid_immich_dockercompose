# unraid_immich_dockercompose: Repo Context

Docker Compose files, an env template and two helper scripts for one live Immich
install on Unraid: NVIDIA GPU, Postgres + VectorChord, Compose Manager plugin.
Sibling to the tools in [`herbiewalker/unraid-scripts`](https://github.com/herbiewalker/unraid-scripts),
including its `immich-backup` tool, which backs up this stack.

Current Immich version: **v4.0.1** (see [CHANGELOG.md](CHANGELOG.md)). Last verified live: 2026-12-23.

## Files

| File | Role |
|---|---|
| `compose/immich.gpu.yml` | Canonical compose. Deploy this one. Mirrors the live stack |
| `compose/immich.cpu.yml` | CPU-only fallback. Keep it in step with the GPU file, minus the GPU settings |
| `env/immich.env.example` | Template for the real `.env`. Carries the pinned version and its history |
| `scripts/pre-create-folders.sh` | Creates the folders the bind volumes need |
| `scripts/fetch-hwaccel-files.sh` | Fetches upstream `hwaccel.*.yml` for a release tag. Usually not needed |
| `reference/upstream-*` | Immich's own compose and example env, verbatim, from the tag in the file header |
| `README.md` | Front door: quickstart, upstream comparison, storage layout, runbook, deferred work |
| `CHANGELOG.md` | Dated history, tagged with the Immich version |
| `CLAUDE.md` | This file |

## Hard constraints: never violate

1. **A live, in-use install.** The photo library and the database must survive every
   change. Never add anything that could delete, re-initialize or relocate
   `/mnt/user/appdata_immich/immich/database/postgres` or the photo share.
2. **No secrets, ever.** The real `.env`, `*.sql` dumps and `*.zip` diagnostics are
   git-ignored. The example env keeps the placeholder `DB_PASSWORD`. No real hostnames,
   LAN IPs, API keys or tokens in any file, commit message or doc. The 172.19.0.x addresses
   are an internal compose subnet and are fine.
3. **Exact version pins.** `IMMICH_VERSION` is an exact release, never `release` and never a
   major-only tag. Pin the ML image the same way (`${IMMICH_VERSION}-cuda`).
4. **No downgrades.** Immich does not support them, not even between patch releases.
   Rollback means restoring a backup. Never document a tag change as a rollback.
5. **Postgres major version and data path change only with a backup and a restore test.**
   Changing either without one can orphan the database.
6. **`reference/` is verbatim upstream.** Only the banner comment at the top of each
   file is ours. When `IMMICH_VERSION` is bumped, re-capture both files from the new tag
   and update the date in the banner.
7. **Shell scripts keep LF line endings.** `.gitattributes` enforces it.

## Safety / verification: run after every edit

The sandbox cannot reach the Unraid host, so edits are checked offline. Nothing counts as
verified until it has run on the host.

```bash
python3 - <<'PY'                                         # compose files parse, volumes line up
import yaml
for f in ("compose/immich.gpu.yml", "compose/immich.cpu.yml"):
    d = yaml.safe_load(open(f))
    mounts = d["services"]["immich-server"]["volumes"]
    assert "server-cache:/cache" in mounts and "server-cache" in d["volumes"], f
print("YAML OK")
PY
bash -n scripts/pre-create-folders.sh && bash -n scripts/fetch-hwaccel-files.sh
# On a host with docker: docker compose -f compose/immich.gpu.yml --env-file env/immich.env.example config -q
```

## Keep in sync

- `compose/immich.gpu.yml` and `compose/immich.cpu.yml` (same services, volumes and mounts).
- `env/immich.env.example`, the README storage table and the README comparison table.
- `README.md`, `CHANGELOG.md` and this file on every change that affects what is running.
- The pinned version appears in: `env/immich.env.example`, the README badge and status line,
  this file, `scripts/fetch-hwaccel-files.sh` (default tag), and the `reference/` banners.

## Conventions

- Commits are authored as `herbiewalker <17956331+herbiewalker@users.noreply.github.com>`
  so they count toward the contribution graph. Plain imperative subjects, `docs(immich):`
  style prefixes as in the existing history.
- Prose is plain. State only what was verified, and say so when something was not.
- The herbiewalker brand banner stays on the compose files and shell scripts. The canonical
  source is `DevPlaybook/templates/brand/brand.sh`.

## Live vs. dev

The stack runs on a single Unraid server. Anything about container health, migrations, GPU
use or paths is **unverified until it has been run there**. Record what was verified, and the
date, in the README and CHANGELOG, and keep the "not yet checked" notes honest.
