# Forgejo Migration: k3s → Talos

Migrated from the k3s cluster (namespace `gitea`, service
`git.cloud.neo-tix.com`) to this cluster (`git.garage.neo-tix.com`).

## Source state at migration time (2026-10)

- **App**: `code.forgejo.org/forgejo/forgejo:14.0.2` (a Gitea fork; the k3s
  deployment was still named `gitea-1622298970`)
- **Data volume**: 10 GiB NFS PVC (`truenas-nfs-dynamic`), 3.2 GiB in use
  (git repositories dominate). The source pod was pinned to that NFS export.
- **Database**: PostgreSQL 11.14 on the k3s cluster (namespace `postgresql`,
  database `gitea`, schema `gitea`, user `gitea`, 337 MB — mostly a 298 MB
  `notice` table), exposed externally by the `postgresql-external`
  LoadBalancer service at `172.20.0.121:5432`.
- **Cache**: `memcache` adapter pointing at a memcached sidecar deployment
  that had been **Pending for weeks** — this was the cause of the source pod
  crash-looping (1,600+ restarts). Forgejo started, reached
  `cache.Init`, and died with `memcache: connect timeout`.
- **act-runner** (Forgejo Actions, `code.forgejo.org/forgejo/runner:12` +
  docker:dind): also crash-looping (503 from the dead instance). Not migrated —
  it was already dead before this migration and its registration token is
  tied to the old instance. Re-register a runner on the new instance if
  Actions are needed.

## What this PR adds

| App       | Namespace | Contents                                                                                                                                                                |
| --------- | --------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `forgejo` | `forgejo` | Forgejo 14.0.2 Deployment, 10 GiB `truenas-iscsi` PVC, ClusterIP service (HTTP), LoadBalancer service (SSH, pinned `172.20.17.142`), HTTPRoute `git.garage.neo-tix.com` |

The database was **not** part of the original PR — it stayed on the k3s
cluster at first, and was moved to the consolidated TrueNAS PostgreSQL
(`172.20.17.150:5432`) on 2026-11-30 (see "Database move" below).

### Deliberate differences from the source

1. **Database moved to the consolidated TrueNAS PostgreSQL.** The
   database was on the k3s cluster (PostgreSQL 11.14, later re-pointed to
   the k3s `postgresql-external` LoadBalancer IP `172.20.0.121:5432`); on
   2026-11-30 it was migrated to the consolidated TrueNAS PostgreSQL at
   `172.20.17.150:5432` (see "Database move" below). User and password are
   unchanged (they live in `app.ini` on the data volume).
2. **Cache adapter `lru`** — the memcached dependency is dropped; app.ini's
   `[cache]` section is rewritten in place on the data volume.
3. **Runs as root, like the source** (the image's s6-overlay `/init` chdirs
   to `/` before exec'ing s6-svscan, whose lock file is CWD-relative —
   `/.s6-svscan/lock` on the rootfs — so a non-root container cannot start
   s6-svscan; a `runAsNonRoot` pod crash-loops on the lock). The data volume
   is still chowned to 1000 by the `fix-ownership` init container on every
   start — this also repairs the source's root-owned `ssh` directory
   (root:root 0700).
4. **`/tmp` is a plain emptyDir** (source mounted it at `/tmp/gitea`).
5. **Explicit resource requests/limits** (source had none).
6. **SSH via a Cilium LoadBalancer VIP** (172.20.17.142) instead of a headless
   service with an unroutable pod IP.
7. **Deployment instead of StatefulSet** — single replica, RWO iSCSI volume;
   matches the repo convention for the other migrated apps. The deployment
   uses `strategy: type: Recreate`: with an RWO volume a default rolling
   update deadlocks — the new pod cannot attach the volume until the old
   pod is deleted, and the Deployment controller will not delete the old
   pod until the new pod is ready (observed during the 17.0.0 upgrade).

### `app.ini`

Lives on the data volume at `/data/gitea/conf/app.ini` (it contains the
database password, `INTERNAL_TOKEN` and `JWT_SECRET`, so it is deliberately
**not** stored in this repo). It was updated in place on the target volume:

- `DOMAIN` / `ROOT_URL` / `SSH_DOMAIN` → `git.garage.neo-tix.com`
- `[cache]` → `ADAPTER = lru`, `HOST` removed
- `[database]` → `HOST = 172.20.17.150:5432` (consolidated TrueNAS
  PostgreSQL; was `172.20.0.121:5432` on k3s); `USER` / `PASSWD` / `NAME` /
  `SCHEMA` unchanged

## Transfer procedure (executed out-of-band, not in this PR)

1. This PR merged → Flux provisions the PVC.
2. Forgejo deployment scaled to 0 (health check recovers once replicas return).
3. Helper pod mounting the new PVC + the source NFS share (read-only):
   `rsync -a` of the whole data volume (3.2 GiB), then
   `chown -R 1000:1000`.
4. `app.ini` patched in place (domain, cache, database host).
5. Deployment scaled back to 1; verified: pod Ready, web UI reachable,
   `git clone` over HTTP and SSH, repository and issue counts. The database
   kept serving from k3s at `172.20.0.121:5432` at the time (moved later —
   see "Database move").

## Database move (2026-11-30, k3s → consolidated TrueNAS PostgreSQL)

As part of the database consolidation (`migration/database-consolidation/`),
the `gitea` database was moved from the k3s cluster
(`postgresql-external`, `172.20.0.121:5432`) to the consolidated TrueNAS
PostgreSQL at `172.20.17.150:5432`.

Procedure (executed out-of-band):

1. Enabled maintenance mode on the source via
   `INSERT INTO gitea.system_setting (setting_key, setting_value, version, created, updated)
   VALUES ('maintenance_mode', '1', 1, $NOW, $NOW)` — the `gitea admin hook`
   CLI was removed in Forgejo 17, so the setting is managed directly in the
   `system_setting` table.
2. `pg_dump` of the `gitea` schema from `172.20.0.121:5432` (3.5 GB) inside a
   probe pod (`postgres:16`) in the `forgejo` namespace.
3. The target `gitea` database on `172.20.17.150` had been pre-created with
   an empty `gitea` schema owned by `postgres`; the schema and tables were
   dropped and the dump restored **as the `gitea` role** so that all 135
   tables + 120 sequences are owned by `gitea` (matching the source
   ownership model). Restoring as `postgres` and reassigning ownership
   (`REASSIGN OWNED BY postgres TO gitea`) hit "required by the database
   system" errors on PG 17 and was abandoned in favor of a clean restore.
4. `app.ini`'s `[database] HOST` re-pointed in place on the data volume:
   `172.20.0.121:5432` → `172.20.17.150:5432`.
5. Deployment restarted (`kubectl rollout restart`); pod came up 1/1 Ready
   with 0 restarts, 0 errors.
6. Maintenance mode disabled on the new database
   (`DELETE FROM gitea.system_setting WHERE setting_key='maintenance_mode'`).
7. Verified: site HTTP 200, no maintenance banner, pod connections visible
   in `pg_stat_activity` on `172.20.17.150`.

The k3s `gitea` database at `172.20.0.121:5432` is now a stale copy (in
maintenance mode) and can be decommissioned with the k3s cluster.

## Follow-ups (not in this PR)

- **DNS**: `git.garage.neo-tix.com` must resolve to the external gateway VIP
  (172.20.17.137) — same pattern as the other `*.garage.neo-tix.com` apps.
  Until then the old `git.cloud.neo-tix.com` record is dead.
- **act-runner**: re-register a new runner on `git.garage.neo-tix.com` if
  Forgejo Actions are wanted (old token is bound to the old instance).
- **Database on k3s: RESOLVED (2026-11-30).** The `gitea` database has been
  moved to the consolidated TrueNAS PostgreSQL (`172.20.17.150:5432`) — see
  "Database move" above. The k3s `postgresql` namespace can now be deleted
  as part of decommissioning (its PVCs use `Delete` reclaim policy; the stale
  `gitea` database there is no longer read by anything).
