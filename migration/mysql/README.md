# MySQL (MariaDB) — reusable database stack for TrueNAS

A standalone, reusable MariaDB stack for TrueNAS (`172.20.17.150`), modeled on
the shared postgres stack in [`database-consolidation`](../database-consolidation/).
Apps connect to it **by external host:port** from their own compose stacks —
the database is not bundled with any app.

Today it backs [phpIPAM](../phpipam/) (`migration/phpipam/`); it is structured
so future apps can add their own databases/users without touching this stack.

## What this is

One container:

| service | image           | role                                                 |
| ------- | --------------- | ---------------------------------------------------- |
| `mysql` | `mariadb:10.11` | MariaDB — bind-mounted data dir, published on `3306` |

On first start it pre-creates:

- a database `phpipam`
- a user `app` with privileges on it

(Both are configurable via `MYSQL_DATABASE` / `MYSQL_USER` in `.env`.)

## Architecture

```
+-------------------------- TrueNAS (172.20.17.150) ------------------------+
|                                                                            |
|   +--------------------- mysql (docker compose) ------------------------+
|   |   mysql (mariadb:10.11)                                              |
|   |     port 3306  <---- host 3306 (published; reachable by apps)        |
|   |     db: phpipam   user: app                                           |
|   |     data: mysql-data (bind mount)                                     |
|   +------------------------------------------------------------------------+
|                                                                            |
+----------------------------------------------------------------------------+
        ^                       ^
        |                       |
   phpIPAM (migration/phpipam)   future apps
   IPAM_DATABASE_HOST=<TrueNAS>:3306
```

## Requirements

- **TrueNAS** with **Docker Compose v2**.
- **Port `3306`** free on TrueNAS (change `MYSQL_PORT` if it is taken).

## Deployment

```bash
# 1. Copy this folder to TrueNAS
scp -r migration/mysql root@172.20.17.150:/mnt/tank/apps/mysql/

# 2. Create the .env on TrueNAS (secrets)
cd /mnt/tank/apps/mysql
cp .env.example .env
# edit .env:
#   MARIADB_ROOT_PASSWORD=***
#   MYSQL_PASSWORD=<strong app DB password>
#   MYSQL_DATABASE=phpipam      # (default)
#   MYSQL_USER=app              # (default)
#   MYSQL_PORT=3306             # (default)

# 3. Start the stack
docker compose up -d

# 4. Verify it is healthy
docker compose ps
docker exec mysql mysqladmin -u root -p"$MARIADB_ROOT_PASSWORD" ping
```

## How apps connect

An app's compose stack refers to this DB by **external host:port** — the
TrueNAS IP and the published port. For example, phpIPAM sets
`IPAM_DATABASE_HOST=172.20.17.150`, `IPAM_DATABASE_PORT=3306`,
`IPAM_DATABASE_USER=app`, `IPAM_DATABASE_NAME=phpipam` (see
[`migration/phpipam`](../phpipam/)).

To add a database for a new app, create it with root access:

```bash
docker exec -it mysql mysql -u root -p"$MARIADB_ROOT_PASSWORD" \
  -e "CREATE DATABASE <name>; CREATE USER '<user>'@'%' IDENTIFIED BY '<pass>';
      GRANT ALL ON <name>.* TO '<user>'@'%'; FLUSH PRIVILEGES;"
```

## Operations

```bash
# On TrueNAS:
docker compose logs mysql
docker compose restart mysql
docker compose down                # stop (data preserved)
docker compose up -d               # start again

# Backup (the only state that matters):
docker exec mysql sh -c 'mysqldump -u app -p"$MYSQL_PASSWORD" phpipam' > phpipam.sql
# or dump everything:
docker exec mysql sh -c 'mysqldump -u root -p"$MARIADB_ROOT_PASSWORD" --all-databases'
```

The bind-mounted data dir holds all data. Back it up with `mysqldump`
— a raw copy of a running MariaDB's data dir is not a safe backup.

## Pitfalls

- **Do not change `MYSQL_PASSWORD` after apps are configured.** The app user's
  password is recorded in each app's `.env`. If you rotate it, update both the
  DB user and every app's `.env` in one step.
- **The port is published by design** — that is how other stacks reach it. If
  you lock it down for debugging, remember to re-publish it.
- **This is a fresh database.** It starts empty (no data carried over from the
  old k3s phpIPAM, which had no reachable DB). phpIPAM's one-time install
  wizard populates it on first run.
