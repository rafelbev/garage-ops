# phpIPAM Migration: k3s → TrueNAS (docker-compose)

This folder contains the **phpIPAM application** part of a two-stack TrueNAS
(`172.20.17.150`) deployment, replacing the k3s helm release
`phpipam-1663512671` (chart `phpipam-1.0.1`, namespace `phpipam`). It follows
the same pattern as [`database-consolidation`](../database-consolidation/):
compose projects copied to TrueNAS and run with `docker compose up`, with the
database as a **separate, reusable stack**
([`mysql`](../mysql/)) that apps refer to by external host:port.

## What this is

Two independent docker-compose stacks on TrueNAS:

| stack        | folder                  | contents                                                     |
| ------------ | ----------------------- | ------------------------------------------------------------ |
| **MySQL DB** | [`../mysql`](../mysql/) | `mariadb:10.11` — bind-mounted data dir, published on `3306` |
| **phpIPAM**  | this folder             | `web` + `cron` (the same images k3s ran), external DB        |

The web and cron containers are the _exact_ images the k3s deployment ran
(`phpipam/phpipam-www:1.5x`, `phpipam/phpipam-cron:1.5x`), so behaviour is
unchanged. The database is **not** in this stack — phpIPAM refers to it by an
**external host:port** (`DB_HOST`), the same way the database-consolidation
apps refer to `K3S_HOST`. Nothing in this stack is database-specific, so it is
portable and the DB stack is reusable by other apps.

## Why this shape

- The k3s phpIPAM pointed both containers at an external database
  (`IPAM_DATABASE_HOST=mysql.intranet.neo-tix.com`) that turned out to be
  **split-DNS and effectively dead** (k3s DNS maps the name to a down host; the
  app is stuck on its install page). A fresh install is acceptable, so no data
  is carried over.
- Keeping the database as a **separate reusable stack** (like the postgres in
  database consolidation) means phpIPAM — and any future app — just point at it
  by external host:port. The app stack stays clean and portable.

## The data question

phpIPAM stores all of its state (IP ranges, subnets, devices, users, config) in
the database — there is no file-based config to migrate. The old k3s external
DB was unreachable from every vantage point tested, so **no data was
recoverable**. The TrueNAS database starts empty and you complete phpIPAM's
one-time install wizard in the browser (the DB connection is pre-filled from
the env vars). If the old DB is ever recovered with data, use
`./migrate.sh import` (see "Importing old data" below).

## Architecture

```
+------------------------------ TrueNAS (172.20.17.150) ------------------------+
|                                                                                 |
|   +--------------- mysql (docker compose, ../mysql) ---------------+          |
|   |   mysql (mariadb:10.11)                                          |          |
|   |     port 3306  <---- host 3306  (published; apps connect here)   |          |
|   |     db: phpipam   user: app   data: mysql-data (bind mount)    |          |
|   +-------------------------------------------------------------------+          |
|                          ^                                                     |
|                          |  IPAM_DATABASE_HOST=172.20.17.150:3306              |
|   +--------------- phpipam (docker compose, this folder) -------------+        |
|   |   web (phpipam/phpipam-www:1.5x)                                   |        |
|   |     port 80  <---- host 18080  (browser access)                    |        |
|   |   cron (phpipam/phpipam-cron:1.5x)   SCAN_INTERVAL=1h              |        |
|   +-------------------------------------------------------------------+        |
|                                                                                 |
+---------------------------------------------------------------------------------+
```

## Requirements

- **TrueNAS** with **Docker Compose v2** (the same host that runs the database
  consolidation).
- **Port `3306`** free on TrueNAS (the MySQL stack; change `MYSQL_PORT` if taken).
- **Port `18080`** (or your chosen `PHPIPAM_HTTP_PORT`) free on TrueNAS (the
  phpIPAM web UI; container port `80`). The default avoids TrueNAS's own `80`/`443`.
- Network reachability to TrueNAS from wherever you will open the web UI.

## Deployment

Deployment is manual, the same way the database consolidation is deployed.
**Deploy the database first, then the app.**

```bash
# --- Stack 1: reusable MySQL database (../mysql) ---
scp -r migration/mysql root@172.20.17.150:/mnt/tank/apps/mysql/
cd   # (on TrueNAS) /mnt/tank/apps/mysql
cp .env.example .env
# edit .env: MARIADB_ROOT_PASSWORD, MYSQL_PASSWORD, MYSQL_PORT (3306)
docker compose up -d

# --- Stack 2: phpIPAM (this folder) ---
scp -r migration/phpipam root@172.20.17.150:/mnt/tank/apps/phpipam/
cd   # (on TrueNAS) /mnt/tank/apps/phpipam
cp .env.example .env
# edit .env: DB_HOST=172.20.17.150, DB_PORT=3306, DB_USER, DB_PASSWORD,
#            DB_NAME=phpipam, PHPIPAM_HTTP_PORT=18080
docker compose up -d

# --- First-run install (one-time, in a browser) ---
# open http://172.20.17.150:18080/
# - phpIPAM shows its install wizard (the DB is empty on first run).
# - The database connection is pre-filled from the env vars; complete the
#   wizard and create the admin account. This creates the schema.
```

Or run the guided helper from the workstation:

```bash
./migrate.sh preflight   # check TrueNAS reachable, external DB up, .env present
./migrate.sh deploy      # print the two-stack steps above
./migrate.sh verify      # after deploying, check the web UI responds
```

## Verification

```bash
# From the workstation:
./migrate.sh verify
# → OK: web UI http://172.20.17.150:18080/ returned HTTP 302/200

# On TrueNAS:
docker compose ps          # (in each stack) services healthy/running
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:18080/
```

A healthy, installed phpIPAM returns `200` or a `3xx` redirect at `/`. A `500`
means the web container cannot reach the DB at `DB_HOST:DB_PORT` — check the
MySQL stack is up and that `DB_HOST`/`DB_PORT`/`DB_USER`/`DB_PASSWORD`/`DB_NAME`
in `.env` match the MySQL stack's credentials.

## Importing old data (optional)

Only needed if the old k3s external DB is recovered and contains data:

```bash
./migrate.sh import
```

This finds a reachable old k3s DB (`172.20.0.26` or `172.20.17.17`), dumps the
`phpipam` database with the `mysql` client, and loads it into the reusable MySQL
stack's MariaDB (via `ssh root@TrueNAS` + `docker exec`). It requires a `mysql`
client on the workstation and SSH access to TrueNAS root. If the old DB is
unreachable, it exits early and the fresh install stands.

## Operations

```bash
# On TrueNAS (in each stack's folder):
docker compose logs web      # phpIPAM web UI logs
docker compose logs cron     # phpIPAM scanner logs (hourly)
docker compose restart web   # restart the web UI
docker compose down          # stop the stack (data is preserved)
docker compose up -d         # start again

# Backup the database (in the mysql stack — the only state that matters):
docker exec mysql sh -c 'mysqldump -u app -p"$MYSQL_PASSWORD" phpipam' > phpipam.sql
```

The bind-mounted data dir (in the MySQL stack) holds all state. Back it
up with `mysqldump` — a raw copy of a running MariaDB's data dir is not a usable
backup.

## Rollback

To go back to the k3s deployment:

1. On TrueNAS: `docker compose down` in both stacks (leave the MySQL data dir if
   you may want the data).
2. The k3s helm release `phpipam-1663512671` was never deleted — it is still
   present in the `phpipam` namespace. Note, however, that it is currently
   broken (its external DB is unreachable), so rolling back restores a
   non-functional instance. Re-point it at a working database before relying
   on it.

## Pitfalls

- **Deploy the MySQL stack before phpIPAM.** phpIPAM has no `depends_on` for the
  DB (it's external), so if the DB isn't up when phpIPAM starts, the web UI
  serves the install page / errors until the DB is reachable. Start the DB
  stack first.
- **The install wizard is required on first run.** With an empty DB, phpIPAM
  serves the install page, not the app. You must complete it in a browser
  (it creates the schema and the admin account). Until then the UI looks
  "empty" — that is expected, not a failure.
- **`DB_PASSWORD` must be stable.** The install wizard records the DB
  credentials into the database. If you change `DB_PASSWORD` in phpIPAM's
  `.env` after the first install, the app will fail to connect. Rotate it by
  updating both the `.env` and the DB user (in the MySQL stack) in one step.
- **`DB_HOST` is an external address by design.** It is how this stack stays
  independent of (and reusable alongside) the MySQL stack. Do not "fix" it to a
  compose service name — there is no DB in this stack.
- **The k3s source is currently broken.** Do not assume the k3s phpIPAM is a
  working reference for data or behaviour — its DB is down and it is stuck on
  the install page.
