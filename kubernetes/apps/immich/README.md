# Immich

Self-hosted [Immich](https://immich.app) photo & video backup, exposed at
`photos.garage.neo-tix.com` via the `envoy-external` Gateway.

Raw manifests (no Helm chart) in `immich/app/`. The upstream
[immich-charts](https://github.com/immich-app/immich-charts) repo (0.14.0 =
v4) is the reference for how upstream expects v4 to be deployed.

## Architecture

Two Deployments that must stay on the **same image version** (the official
chart pins the ML image to the server version):

| Component | Image                                               | Port | Notes                                                                                   |
| --------- | --------------------------------------------------- | ---- | --------------------------------------------------------------------------------------- |
| `server`  | `ghcr.io/immich-app/immich-server:v4.0.1`           | 2283 | `/cache` emptyDir (v4 requirement)                                                      |
| `ml`      | `ghcr.io/immich-app/immich-machine-learning:v4.0.1` | 3003 | model cache emptyDir, `TRANSFORMERS_CACHE`/`HF_XET_CACHE`/`MPLCONFIGDIR` under `/cache` |

Volumes: `media-pvc` (library, static NFS from TrueNAS
`172.20.17.150:/mnt/storage/media/Photos`, 4Ti), `documents-pvc` and
`sync-pvc` (4Ti each), plus an `emptyDir` `cache` mounted at `/cache` on the
server (v4 compose mounts `./cache:/cache`; chart default is emptyDir).

External state (not in-cluster):

- **Postgres**: the consolidated instance on the TrueNAS host
  (`172.20.17.150:5432`, PG18 + pgvector + vchord, see
  `migration/database-consolidation/`). Database/user `immich`, password in
  the sops secret `immich-db`.
- **Redis**: shared standalone `redis.intranet.neo-tix.com:6379`, database 0
  (see `docs/redis.md`), password in the sops secret `immich-redis`.
- **Server config** lives in the database: table `system_metadata`, key
  `system-config` (jsonb) — query it to see configured ML models etc.
  (There is no `config` table.)

## v4 migration (PR #859)

- **VectorChord >= 0.4 is a hard requirement** (immich #34271; the server
  checks on startup and refuses to start otherwise). Verified on the live DB:
  `vchord` 1.1.1, PostgreSQL 18.7, pgvector 0.8.7 — all inside the accepted
  ranges (`>=0.4 <2`, `>=14 <20`, `>=0.7 <2`). PG19 is optional for now
  (only `<18` is deprecated, in v5).
- **`/cache` volume** added to the server (upstream compose + chart #433).
- **`IMMICH_MACHINE_LEARNING_URL` is deprecated** in v4 →
  `IMMICH_CONFIG_MACHINE_LEARNING_URLS` (same value; the official chart #436
  does the same). `IMMICH_CONFIG_*` variables lock the setting in the web UI.
- **ML model revision**: v4 defaults `MACHINE_LEARNING_MODEL_REVISION` to
  `v2` (new model set). Existing instances keep `ViT-B-32__openai` — the v4
  migration `KeepClipModelForExistingInstances` pins it for instances that
  never set a model — and ML v4 still serves it (it is in the supported
  `_OPENCLIP_MODELS`), so **existing embeddings stay valid; no re-embedding**.
  The face model (`antelopev2`) is revision-independent.
- **Helmet is enabled by default** (`IMMICH_HELMET_FILE=true`): no action
  needed here — single-origin web UI behind Envoy Gateway, no iframe
  embedding or custom map styles in use.
- **Mobile apps**: v2 mobile apps are not supported by a v4 server; clients
  must be updated to v3/v4.

## Pitfalls for future bumps

- Renovate tracks `immich-server` and `immich-machine-learning` as separate
  images — bump both in the same PR (monorepo, shared version tags).
- Before merging a major bump, verify the extension versions on the
  consolidated Postgres (`SELECT extname, extversion FROM pg_extension` on
  the `immich` database) against the ranges in the release notes; the server
  refuses to start when out of range.
- Check the v4-style migration guide (https://immich.app/blog/v4-migration)
  and the immich-charts release for new required volumes/env vars.
