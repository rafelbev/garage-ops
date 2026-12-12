# Open Web UI

Self-hosted [Open Web UI](https://github.com/open-webui/open-webui) — a chat UI
for LLM backends. Exposed at `chat.garage.neo-tix.com`. Deployed from the
upstream [open-webui Helm chart](https://open-webui.github.io/helm-charts/)
via Flux.

## Architecture

- **StatefulSet `open-webui`** (2 replicas) — the
  `ghcr.io/open-webui/open-webui:v0.14.0` image. The app is stateless: all
  durable state lives in PostgreSQL, so the replicas are interchangeable. It
  runs as a StatefulSet so Pods start one at a time (OrderedReady), which keeps
  the startup DB migration race-free — see "Schema migrations on upgrade".
- **PostgreSQL backend** — the database is the consolidated Postgres at
  `172.20.17.150:5432` (database `openwebui`, role `openwebui`). This replaces
  the previous per-replica SQLite database that lived on an iSCSI-mounted
  volume. Moving the DB off the iSCSI volume is the main performance win, and
  it is what makes the 2-replica deployment possible.
- **Vector DB is pgvector** — embeddings are stored in the same Postgres
  database via the `vector` extension (`VECTOR_DB=pgvector`,
  `PGVECTOR_DB_URL` = the same `DATABASE_URL`). This is shared across both
  replicas. The previous ChromaDB (local SQLite under the data dir) cannot be
  shared across replicas, so it was dropped.
- **Shared storage** — a `truenas-nfs` RWX PVC (`10Gi`) holds uploads and the
  model cache. The database no longer lives here.
- **LLM backend is external** — the OpenAI-compatible endpoint is the
  self-hosted LiteLLM proxy (`https://litellm.garage.neo-tix.com/v1`). No API
  key is required; the chart's `openaiApiKey` is left empty so no
  `OPENAI_API_KEY` is set.
- **Redis is out-of-cluster.** The WebSocket manager uses the shared
  out-of-cluster Redis at `redis.intranet.neo-tix.com` (see below), not the
  Redis the chart bundles.

## Redis (out-of-cluster)

Open Web UI uses Redis as its WebSocket manager (task queues, realtime
multi-client updates). Per the cluster-wide rule of one logical database per
app (see `docs/redis.md` for the authoritative allocation table), Open Web UI
takes **database index `3`** (db `0` is immich's, db `1` is penpot's, db `2` is
firecrawl's).

The chart's bundled Redis is disabled (`websocket.redis.enabled: false`), and
the connection URL is sourced from the SOPS secret `open-webui` (key
`redis-url`, value `redis://:***@redis.intranet.neo-tix.com:6379/3`) via
`websocket.existingSecret` / `websocket.existingSecretKey`. The full URL
travels in the secret because Open Web UI reads a single `redis://user:***@host:port/db`
string for both `REDIS_URL` and `WEBSOCKET_REDIS_URL`.

> Note: `websocket.enabled` must stay `true` for the external Redis to be
> used — with it `false`, Open Web UI runs with no WebSocket support and never
> connects to Redis at all.

## PostgreSQL backend

The database was migrated from SQLite to the consolidated Postgres at
`172.20.17.150:5432`. The connection string (including the password) lives in
the SOPS secret `open-webui` under the key **`database-url`**, and is injected
as both `DATABASE_URL` and `PGVECTOR_DB_URL` via `extraEnvVars`. The password
is never committed to git.

The relevant environment variables (all set in `extraEnvVars`):

| Variable                     | Value                                                                                  | Notes                                                                                                                                 |
| ---------------------------- | -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- |
| `DATABASE_URL`               | `postgresql://openwebui:***@172.20.17.150:5432/openwebui` (from secret `database-url`) | Main database                                                                                                                         |
| `PGVECTOR_DB_URL`            | same as `DATABASE_URL` (from secret `database-url`)                                    | Vector store; defaults to `DATABASE_URL`                                                                                              |
| `VECTOR_DB`                  | `pgvector`                                                                             | Use pgvector, not the default ChromaDB                                                                                                |
| `ENABLE_DB_MIGRATIONS`       | `true`                                                                                 | App runs `alembic upgrade head` at startup; safe because Pods start one at a time (OrderedReady) — see "Schema migrations on upgrade" |
| `DATABASE_POOL_SIZE`         | `15`                                                                                   | Connection pool size (per the docs)                                                                                                   |
| `DATABASE_POOL_MAX_OVERFLOW` | `20`                                                                                   | Max overflow above the pool size                                                                                                      |
| `THREAD_POOL_SIZE`           | `2000`                                                                                 | Thread pool size (per the docs)                                                                                                       |

### DB + role setup (run once, as the Postgres superuser)

Open Web UI does **not** create the database or role for you — it only creates
tables and runs Alembic migrations. The database, role, `vector` extension, and
schema grants must be created first, by the superuser:

```sql
-- In the postgres database (as superuser):
CREATE DATABASE openwebui;
CREATE ROLE openwebui LOGIN PASSWORD '<password>';
GRANT ALL PRIVILEGES ON DATABASE openwebui TO openwebui;

-- Connect to the openwebui database (as superuser):
CREATE EXTENSION IF NOT EXISTS vector;
GRANT ALL ON SCHEMA public TO openwebui;
```

The `vector` extension is **non-trusted**, so the `openwebui` role cannot create
it itself. Pre-creating it here means the app's own
`CREATE EXTENSION IF NOT EXISTS vector` (it runs with
`PGVECTOR_CREATE_EXTENSION=true` by default) is a harmless no-op. The
`GRANT ALL ON SCHEMA public` is required because, since Postgres 15, the `public`
schema is no longer writable by non-superusers by default — the role needs
CREATE privilege there to create tables (via Alembic and the pgvector
`document_chunk` table).

### Data migration (SQLite → Postgres)

Open Web UI does **not** migrate the SQLite database for you. Setting
`DATABASE_URL` gives you a fresh PostgreSQL schema; the existing SQLite data is
not copied over. So the migration is a separate, pre-production step:

1. Back up the SQLite DB and the Chroma vector DB (they are in the data dir of
   the running pod).
2. Let Open Web UI create the Postgres schema: run it once against
   `DATABASE_URL` with `ENABLE_DB_MIGRATIONS=true` (or run
   `alembic upgrade head` directly). This applies all 76 Alembic migrations.
3. Copy the SQLite rows into Postgres in foreign-key order. The migration
   script in this repo does this:
   `migration/open-webui-to-postgres/migrate_sqlite_to_pg.py`.

    It skips `migratehistory`/`alembic_version`, inserts tables in topological
    order (parents before children, self-referencing tables inserted in
    multiple passes), skips orphan rows that SQLite tolerated but Postgres
    rejects, and casts JSON columns properly (native values are serialized with
    `json.dumps`).

    ```bash
    python3 migration/open-webui-to-postgres/migrate_sqlite_to_pg.py \
      --sqlite /path/to/webui.db \
      --pg-dsn postgresql://openwebui:***@172.20.17.150:5432/openwebui \
      --dry-run   # drop --dry-run to actually migrate
    ```

    The source DB must be a consistent snapshot (no write in flight). The
    migration was verified against a local Postgres 16: all 54 tables migrated,
    12,534 rows committed, and a 3-row `chat_file` orphan (a `chat_file` row
    referencing a `chat` id that does not exist in SQLite — SQLite does not
    enforce FKs) was skipped and reported.

4. Verify the row counts match between SQLite and Postgres, then cut over.

### Vector DB / embeddings

Setting `VECTOR_DB=pgvector` before the first start means the app creates the
`document_chunk` table and stores embeddings in Postgres. **Existing ChromaDB
embeddings are not migrated** — any RAG/vector-indexed content (e.g. the
`web-search`, `file`, and `memory` collections in the old Chroma store) will
need to be re-indexed, or accepted as lost. This is an open design decision:
re-indexing can be done by re-adding documents to Open Web UI (which re-embeds
them) or by a one-off re-indexing script.

### Cut-over runbook (PVC swap + deploy)

The storage class cannot be changed on an existing PVC, so the old
`truenas-iscsi` PVC must be deleted and a fresh `truenas-nfs` PVC created.
Because the chart's `initContainer` runs `cp -R -n /app/backend/data/*
/tmp/app-data/`, which **fails on an empty data dir**, the new PVC must be
populated _before_ the Deployment is scaled up. The sequence used here:

1. **Back up the data you want to keep** (uploads + model cache; the DB and
   Chroma vector store are dropped). The model cache uses Hugging Face
   symlinked blobs, so `kubectl cp` will skip the symlinks and leave a broken
   cache — capture it as a tar instead, which preserves them:
    ```bash
    # one-shot probe pod mounting the old PVC at /data:
    kubectl exec <pod> -n open-webui -- sh -c "tar -cf /tmp/data.tar -C /data uploads cache"
    kubectl cp <pod>:/tmp/data.tar /tmp/data.tar -n open-webui
    ```
2. **Delete the old PVC**:
    ```bash
    kubectl delete pvc open-webui -n open-webui
    ```
3. **Create the new PVC** to match the chart's spec exactly (the chart
   provisions this same PVC; creating it first lets you populate it before the
   pods start). Use the exact labels the chart renders (`helm template
   open-webui ... --show-only templates/pvc.yaml`) so Flux sees no diff:
    ```yaml
    apiVersion: v1
    kind: PersistentVolumeClaim
    metadata:
        name: open-webui
        namespace: open-webui
        labels:
            helm.sh/chart: open-webui-18.4.0
            app.kubernetes.io/version: "0.13.4"
            app.kubernetes.io/managed-by: Helm
            app.kubernetes.io/name: open-webui
            app.kubernetes.io/instance: open-webui
            app.kubernetes.io/component: open-webui
    spec:
        accessModes: [ReadWriteMany]
        resources:
            requests:
                storage: 10Gi
        storageClassName: truenas-nfs
    ```
4. **Populate the new PVC**: mount it in a probe pod, copy the tar in, and
   extract it (preserves the symlinks).
5. **Push the HelmRelease** (`replicaCount: 2`). Flux deletes the old
   StatefulSet, sees the PVC already exists and matches, and creates the
   Deployment with two replicas.
6. **Verify**: pods are `Ready`, the app connects to Postgres, the UI works,
   and uploads are present.

> Note: if you do not need to preserve uploads or the model cache, you can
> skip steps 1 and 4 and go straight from deleting the old PVC to pushing the
> HelmRelease. The model cache will be rebuilt (re-downloaded) on first use if
> needed.

## Configuration

- **HelmRelease `open-webui`** — chart `open-webui` `18.5.0`, image
  `ghcr.io/open-webui/open-webui:v0.14.0`. Websocket wired to the shared
  out-of-cluster Redis (see "Redis" above). `persistence` uses `truenas-nfs`
  (RWX, 10Gi). `workload.kind: StatefulSet`, `replicaCount: 2`, and
  `ENABLE_DB_MIGRATIONS=true` so the app migrates its schema at startup without
  racing — the StatefulSet's OrderedReady policy starts Pods one at a time — see
  "Schema migrations on upgrade". The chart version and the image tag are
  separate Renovate-managed dependencies — the chart's `appVersion` is only a
  default, superseded by the explicit `image.tag`.
- **Secret `open-webui`** (SOPS-encrypted) — `redis-url` (the full connection
  URL to the shared out-of-cluster Redis, db index `3`), `webui-secret-key`
  (a stable `WEBUI_SECRET_KEY`, see below), and `database-url` (the full
  Postgres connection string, db `openwebui`).

## WEBUI_SECRET_KEY

Open Web UI signs its JWT session tokens (and encrypts some state) with
`WEBUI_SECRET_KEY`. When the env var is unset, the container falls back to
generating a fresh key on every boot and printing
`No WEBUI_SECRET_KEY environment variable set, loading from file.` — which
invalidates existing sessions on each restart. We set it explicitly from the
SOPS secret (`webui-secret-key`) via `extraEnvVars`, so the key is stable and
managed in git. The value is a 32-byte random hex string.

> Note: if the key is ever rotated, all existing sessions are invalidated
> (users re-login); stored passwords are unaffected (they are bcrypt-hashed,
> not keyed by `WEBUI_SECRET_KEY`).

## Schema migrations on upgrade

Open WebUI migrates its own schema at startup: `config.py` runs
`run_migrations()` (the alembic API, `upgrade head`) at import time whenever
`ENABLE_DB_MIGRATIONS` is true (the app default, `env.py`:
`os.getenv('ENABLE_DB_MIGRATIONS', 'True')`). This deployment keeps **two
replicas** for availability, runs them as a **StatefulSet** (`workload.kind:
StatefulSet`), and sets `ENABLE_DB_MIGRATIONS=true`. A StatefulSet's
`podManagementPolicy` defaults to **OrderedReady**, so Pods start one at a
time — each only after the previous is Ready — and its RollingUpdate
`updateStrategy` also replaces them one at a time. The startup migration
therefore never races, and it happens automatically on every bump or restart.
The chart itself contains no migration hook or Job (checked 18.5.0 and 19.0.0),
so the app-side startup migration is the only automatic path.

Why the StatefulSet matters, and what it does not fix:

- Two pods starting at once would both run `alembic upgrade head`; alembic has
  no advisory lock, so they race — one fails on an already-applied migration
  and crash-loops. A no-surge **Deployment** rollout only serializes the pods a
  rollout replaces, so a fresh install or a full restart (node outage, mass
  eviction) still starts both pods at once. The StatefulSet's OrderedReady
  policy serializes **every** start path — fresh install, restart, rollout, and
  recreation after an eviction — which is why it replaces the Deployment here.
  **Do not set `podManagementPolicy: Parallel` while the flag is true.**
- During a rollout the old pod keeps serving old code while a new pod
  migrates. Purely additive migrations are fine, but a _renaming_ migration
  briefly breaks the old pod's queries (v0.14.0 renames `chat.tasks` →
  `chat.todos`) until the old pod is replaced — a short window inherent to
  rolling updates that carry a breaking schema change.
- The Service stays a normal **ClusterIP** Service (not headless). open-webui
  is stateless and does not use per-Pod DNS, so a headless governing service is
  not needed; the StatefulSet's `serviceName` just references this ClusterIP
  Service. Envoy Gateway needs a dedicated endpoint-routing fallback to reach a
  headless Service under `routingType: Service` (envoyproxy/gateway#7849) —
  keeping the proven ClusterIP Service avoids depending on that.
- If a migration ever fails, the new pod crash-loops (loud and visible) and the
  StatefulSet update stalls until you fix it with the manual runbook below.

### Incident (why this exists)

The v0.13.5 → v0.14.0 bump (PR #724,
merged 2026-12-10): Flux rolled the Deployment, but no one ran the migrations,
so the DB stayed at revision `5e7a2c9d4b13` while the image's head was
`3b7e1c9a5f20` — 9 pending migrations. Chat creation failed with
`column "chat.task_id" does not exist`, and the background scheduler logged
the error every second for ~20 hours until the migrations were applied on
2026-12-11.

### Manual migration runbook (fallback)

Use this when startup auto-migration fails (the pod crash-loops on a bad
migration), when recovering a DB that drifted behind, or when running multiple
replicas with `ENABLE_DB_MIGRATIONS=false`.

1. **Check how far behind the DB is.** Any running pod works — the image ships
   `alembic` on its PATH and `DATABASE_URL` is in the pod env (wired from the
   `open-webui` secret, key `database-url`):

    ```bash
    kubectl -n open-webui exec <pod> -- sh -c \
      'cd /app/backend/open_webui && alembic current && alembic heads'
    ```

    If `current` differs from `heads`, migrations are pending;
    `alembic history -r <current>:heads` lists them.

2. **Back up first.** Some migrations are irreversible — `3b7e1c9a5f20` hashes
   stored API keys in place and its `downgrade()` is a no-op (`pass`) — so the
   dump is a **restore, not a rollback**: if you must go back to the old image,
   restore the dump and pin the image tag together. `pg_dump` must be ≥ the
   server's major version — the server is PostgreSQL 18, so use a
   `postgres:18-alpine` probe pod that reads the connection string from the
   secret:

    ```yaml
    # owui-dump.yaml
    apiVersion: v1
    kind: Pod
    metadata:
        name: owui-dump
        namespace: open-webui
    spec:
        restartPolicy: Never
        containers:
            - name: dump
              image: postgres:18-alpine
              command: ["sleep", "3600"]
              env:
                  - name: DATABASE_URL
                    valueFrom:
                        secretKeyRef:
                            name: open-webui
                            key: database-url
    ```

    ```bash
    kubectl apply -f owui-dump.yaml
    kubectl -n open-webui wait --for=condition=Ready pod/owui-dump --timeout=120s
    kubectl -n open-webui exec owui-dump -- sh -c \
      'pg_dump "$DATABASE_URL" -Fc -f /tmp/openwebui-pre-migration.dump'
    kubectl -n open-webui cp owui-dump:/tmp/openwebui-pre-migration.dump \
      ./openwebui-pre-migration.dump
    kubectl -n open-webui delete pod owui-dump
    ```

3. **Apply.** First confirm every pod runs the new image — a rollout that has
   not finished, or a rollback, leaves a replica on the old image that will
   read the new schema and fail:

    ```bash
    kubectl -n open-webui get pods -o jsonpath='{range .items[*]}{.metadata.name}={.spec.containers[0].image}{"\n"}{end}'
    ```

    The migrations are additive DDL and column renames; the locks are brief and
    new-image pods keep serving (they pick the new schema up immediately). A
    running pod does not re-run migrations (only at startup), so an online apply
    is safe regardless of the flag:

    ```bash
    kubectl -n open-webui exec <pod> -- sh -c \
      'cd /app/backend/open_webui && alembic upgrade head'
    ```

4. **Verify.** `alembic current` equals `heads`; the columns named in the
   error exist (check `information_schema.columns`); `UndefinedColumn` errors
   stop in the pod logs within a minute. No restart is needed — the running
   app picks the new schema up immediately.

## Pitfalls

- **The `vector` extension is non-trusted.** The `openwebui` role cannot
  `CREATE EXTENSION vector` — it must be pre-created by the superuser (see the
  DB + role setup above). Otherwise the app fails on first boot with a
  permission error.
- **Startup migrations need serialized pod startup.** `ENABLE_DB_MIGRATIONS=true`
  makes the app run `alembic upgrade head` at every startup; that is only
  race-free when pods start one at a time. The StatefulSet's OrderedReady policy
  provides that on every start path — fresh install, restart, rollout, and
  eviction. Setting `podManagementPolicy: Parallel` (or reverting to a
  Deployment) lets two pods migrate simultaneously and one crash-loops. The
  v0.14.0 bump (PR #724) ran with the flag `false` and no manual migration, so
  the app served against the old schema for ~20 hours (`chat.task_id` missing)
  — see "Schema migrations on upgrade" above.
- **The `vector` extension must exist in the database.** If it was not
  pre-created and `PGVECTOR_CREATE_EXTENSION` is left at its default (`true`),
  the pod will crash-loop. Create it as the superuser, or set
  `PGVECTOR_CREATE_EXTENSION=false` after the superuser creates it.
- **The PVC swap is the risky cutover.** Deleting the old `truenas-iscsi` PVC
  loses all data on it. Copy uploads + cache first, and only delete the old
  PVC after the data is safely stored. There is no backup of the old PVC once
  it is deleted.
- **Vector embeddings are not migrated.** Switching to `pgvector` drops the
  existing ChromaDB embeddings. Re-index any content that relies on them, or
  accept the loss.
- **Postgres pool sizing.** With 2 replicas and the default pool, the
  combined connection count is `2 × (15 + 20)` in the worst case. Make sure the
  Postgres `max_connections` headroom covers this (the consolidated Postgres
  serves multiple apps). The values above (`DATABASE_POOL_SIZE=15`,
  `DATABASE_POOL_MAX_OVERFLOW=20`) follow the Open Web UI docs.
