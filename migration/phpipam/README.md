# phpIPAM Migration: k3s → TrueNAS (docker-compose)

This folder contains a **self-contained** docker-compose deployment of
[phpIPAM](https://phpipam.com/) for TrueNAS (`172.20.17.150`), replacing the
k3s helm release `phpipam-1663512671` (chart `phpipam-1.0.1`, namespace
`phpipam`). It follows the same pattern as
[`database-consolidation`](../database-consolidation/): a compose project that
is copied to TrueNAS and run with `docker compose up`.

## What this is

A three-container stack:

| service | image                       | role                                               |
| ------- | --------------------------- | -------------------------------------------------- |
| `db`    | `mariadb:10.11`             | MariaDB — the phpIPAM database (persistent volume) |
| `web`   | `phpipam/phpipam-www:1.5x`  | The web UI (same image k3s ran)                    |
| `cron`  | `phpipam/phpipam-cron:1.5x` | The hourly scanner (same image k3s ran)            |

The web and cron containers are the _exact_ images the k3s deployment ran, so
behaviour is unchanged. The only architectural change: **the database is now
local to the compose stack** instead of an external `mysql.intranet.neo-tix.com`
host. The DB has **no published port** — it is reachable only inside the
compose network.

## Why the database became local

The k3s phpIPAM pointed both containers at an external database
(`IPAM_DATABASE_HOST=mysql.intranet.neo-tix.com`). That external DB turned out
to be **split-DNS and effectively dead**:

- The **k3s cluster DNS** (`172.20.0.3`) resolves `mysql.intranet.neo-tix.com`
  to `172.20.0.26` — a host that is **down** (100% packet loss).
- The **workstation DNS** resolves the same name to `172.20.17.17` — a host that
  is up, but whose `:3306` is unreachable (firewalled; `Connection refused` from
  the workstation, timeout from the k3s node host network).
- The k3s phpIPAM web container is **stuck on its install page**, logging
  `Could not connect to database! ... getaddrinfo failed: Name does not resolve`
  in a loop.

So the k3s instance has **no accessible data** and depends on a dead external
DB. Making the database local to TrueNAS removes that broken dependency and
matches the architecture direction of the database consolidation (databases
move to TrueNAS). Because no data is reachable on the k3s side, this is
effectively a **fresh, self-contained install** — see "The data question" below.

## The data question

phpIPAM stores all of its state (IP ranges, subnets, devices, users, config) in
the database — there is no file-based config to migrate. The external DB was
unreachable from every vantage point tested (k3s pod network, k3s node host
network, workstation), so **no data was recoverable** at the time of writing.
The TrueNAS stack starts empty and you complete phpIPAM's one-time install
wizard in the browser (the DB connection is pre-filled from the env vars).

If the old external DB is ever recovered and found to contain data, use
`./migrate.sh import` to dump it and load it into the TrueNAS stack (see
"Importing old data" below).

## Architecture

```
+---------------------- TrueNAS (172.20.17.150) ----------------------+
|                                                                      |
|   +--------------------------- phpipam (docker compose) ------------+
|   |                                                                  |
|   |   web (phpipam/phpipam-www:1.5x)                                 |
|   |     port 80  <---- host 18080 (browser access)                   |
|   |     IPAM_DATABASE_HOST=db                                         |
|   |        |                                                         |
|   |   cron (phpipam/phpipam-cron:1.5x)   SCAN_INTERVAL=1h             |
|   |     IPAM_DATABASE_HOST=db                                         |
|   |        |                                                         |
|   |        +----> db (mariadb:10.11)  volume phpipam-db-data          |
|   |                 no published port (compose-network only)         |
|   +-------------------------------------------------------------------+
|                                                                      |
+------------------------------------------------------------------------+
```

## Requirements

- **TrueNAS** with **Docker Compose v2** available (the same host that runs the
  database consolidation).
- **Port `18080`** (or your chosen `PHPIPAM_HTTP_PORT`) free on TrueNAS. It is
  mapped to container port `80`. The default `18080` is chosen to avoid
  colliding with TrueNAS's own `80`/`443` UI.
- Network reachability to TrueNAS from wherever you will open the web UI.

## Deployment

Deployment is manual, the same way the database consolidation is deployed:
copy the folder to TrueNAS and run `docker compose up`.

```bash
# 1. Copy this folder to TrueNAS
scp -r migration/phpipam root@172.20.17.150:/mnt/tank/apps/phpipam/

# 2. Create the .env on TrueNAS (secrets)
cd /mnt/tank/apps/phpipam
cp .env.example .env
# edit .env:
#   MARIADB_ROOT_PASSWORD=***
#   MARIADB_PASSWORD=<strong app DB password>
#   PHPIPAM_HTTP_PORT=18080          # change if 18080 is taken

# 3. Start the stack
docker compose up -d

# 4. First-run install (one-time, in a browser)
#    open http://172.20.17.150:18080/
#    - phpIPAM shows its install wizard (the DB is empty on first run).
#    - The database connection is pre-filled from the env vars; complete the
#      wizard and create the admin account. This creates the schema.
```

Or run the guided helper from the workstation:

```bash
./migrate.sh preflight   # check TrueNAS reachable, compose file, .env present
./migrate.sh deploy      # print the steps above
./migrate.sh verify      # after deploying, check the web UI responds
```

## Verification

```bash
# From the workstation:
./migrate.sh verify
# → OK: web UI http://172.20.17.150:18080/ returned HTTP 302/200

# On TrueNAS:
docker compose ps          # all three services healthy/running
docker compose logs db     # MariaDB finished initializing
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:18080/
```

A healthy, installed phpIPAM returns `200` or a `3xx` redirect at `/`. A `500`
means the web container cannot reach `db` — check `docker compose logs db` and
that the DB container is healthy.

## Importing old data (optional)

Only needed if the old external DB is recovered and contains data:

```bash
./migrate.sh import
```

This finds a reachable old DB (`172.20.0.26` or `172.20.17.17`), dumps the
`phpipam` database with the `mysql` client, and loads it into the TrueNAS
stack's MariaDB (via `ssh root@TrueNAS` + `docker exec`). It requires a `mysql`
client on the workstation and SSH access to TrueNAS root. If the old DB is
unreachable, it exits early and the fresh install stands.

## Operations

```bash
# On TrueNAS:
docker compose logs -f web      # web UI logs
docker compose logs cron        # scanner logs (hourly)
docker compose restart web      # restart the web UI
docker compose down             # stop the stack (volume data is preserved)
docker compose up -d            # start again

# Backup the database (the only state that matters):
docker exec phpipam-db mysqldump -u phpipam -p phpipam > phpipam.sql
```

The persistent volume `phpipam-db-data` holds all state. Back it up by
`mysqldump` (above) — a volume backup alone is not a usable backup of a
running MariaDB.

## Rollback

To go back to the k3s deployment:

1. On TrueNAS: `docker compose down` (leave the volume if you may want the data).
2. The k3s helm release `phpipam-1663512671` was never deleted — it is still
   present in the `phpipam` namespace. Note, however, that it is currently
   broken (its external DB is unreachable), so rolling back restores a
   non-functional instance. Re-point it at a working database before relying
   on it.

## Requirements summary

- TrueNAS with Docker Compose v2.
- Port `18080` free (or set `PHPIPAM_HTTP_PORT` to a free port).
- Browser access to `http://<TrueNAS>:$PHPIPAM_HTTP_PORT/` to complete the
  one-time install wizard.

## Pitfalls

- **The install wizard is required on first run.** With an empty DB, phpIPAM
  serves the install page, not the app. You must complete it in a browser
  (it creates the schema and the admin account). Until then the UI looks
  "empty" — that is expected, not a failure.
- **`MARIADB_PASSWORD` must be stable.** The install wizard records the DB
  credentials into the database. If you change `MARIADB_PASSWORD` in `.env`
  after the first install, the app will fail to connect. Rotate it by
  updating both the `.env` and the DB user in one step if you ever must.
- **Do not publish the DB port.** The MariaDB container deliberately has no
  published port. If you add one for debugging, remove it afterwards — the DB
  should only be reachable from the compose network.
- **Split-DNS is the root cause of the old breakage.** Never rely on
  `mysql.intranet.neo-tix.com` resolving correctly across the k3s and TrueNAS
  networks; they resolve it to different IPs. This deployment avoids the
  hostname entirely (the containers talk to `db` by compose service name).
- **The k3s source is currently broken.** Do not assume the k3s phpIPAM is a
  working reference for data or behaviour — its DB is down and it is stuck on
  the install page.
