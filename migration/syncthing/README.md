# Syncthing Migration: k3s → TrueNAS (docker-compose)

This directory is a self-contained **docker-compose** stack for Syncthing on
the TrueNAS fileserver (**172.20.17.150**), replacing the former k3s Syncthing
instance. Same deployment pattern as the sibling stacks
([`../database-consolidation`](../database-consolidation/),
[`../mysql`](../mysql/), [`../phpipam`](../phpipam/)): the stack directory
lives on TrueNAS and is started with `docker compose up -d`.

## What this is

One container:

| service     | image                       | role                                                           |
| ----------- | --------------------------- | -------------------------------------------------------------- |
| `syncthing` | `syncthing/syncthing:2.2.0` | Syncthing — config + synced data bind-mounted, host networking |

State (both on the stack directory, i.e. on a TrueNAS dataset):

- `./config` → `/var/syncthing/config` — device keys + configuration (**back this up**)
- `./data` → `/var/syncthing/data` — synced folders live under this path

## Why this shape

- **Host networking.** The official image requires it: with bridge networking
  the container sits on 172.17.0.0/16, local discovery never finds it, and
  peers can only connect via explicit addresses. Host mode binds the real
  ports on the TrueNAS host — 8384/tcp (GUI), 22000/tcp+udp (sync),
  21027/udp (discovery) — so there is no `ports:` section and no NAT.
- **Pinned image.** `syncthing/syncthing:2.2.0` (released 2026-12-08) is pinned
  to the exact version; 2.x is a protocol major, so a tag bump must be
  deliberate. The image entrypoint handles PUID/PGID/TZ itself.
- **No `.env` secrets.** The only tunables are dataset-ownership ids and the
  timezone (`.env.example` → `.env`, all optional with defaults).

## Deployment

1. **Place the stack on TrueNAS** — copy this directory to the dockge stacks
   path used by the sibling stacks, e.g.:

    ```bash
    # on TrueNAS, as root
    mkdir -p /mnt/.ix-apps/app_mounts/dockge/stacks/syncthing
    # copy docker-compose.yaml, .env.example, README.md there, then:
    cd /mnt/.ix-apps/app_mounts/dockge/stacks/syncthing
    mkdir -p config data
    chown -R 1000:1000 config data   # match PUID/PGID from .env
    cp .env.example .env             # adjust PUID/PGID if the datasets use another owner
    ```

2. **Start the stack:**

    ```bash
    docker compose up -d
    docker compose ps   # syncthing should show "healthy" after ~15s
    ```

3. **First-launch setup** — open `http://172.20.17.150:8384`:
    - **Actions → Settings → GUI**: set a GUI **username and password** — the
      GUI is open on the LAN by default, so a password is mandatory.
    - **Add Folders**: share a directory with the container path
      `/var/syncthing/data/<folder>` (the host bind mount), then share it with
      each peer device.
    - **Pair peers**: on each peer, add the device ID of `truenas-syncthing`
      (Actions → Show ID). Device IDs are stable across restarts — they live in
      `config/`.

## Migration notes

- The old k3s instance is **gone with the cluster** (k3s switched off; its
  config PVC is not recoverable from here). There is no in-place migration:
  device IDs and folder shares must be recreated on both sides.
- If the old instance synced data that lived on TrueNAS-backed storage, point
  the new folder at the same dataset path (mounted under `./data`) and re-share
  with the same peers — the data itself needs no transfer.
- Peers keep their own device IDs; only the TrueNAS side is new. Remove stale
  peer entries pointing at the dead k3s device on each peer.

## Ports / firewall

| Port  | Proto    | Purpose         | Exposure                                      |
| ----- | -------- | --------------- | --------------------------------------------- |
| 8384  | tcp      | GUI             | LAN only — never port-forward from the router |
| 22000 | tcp, udp | sync traffic    | LAN; forward only for remote peers            |
| 21027 | udp      | local discovery | LAN only                                      |

Remote (off-LAN) peers: keep discovery/relay on and add the peer by its device
ID, or do explicit port-forwarding of 22000/tcp+udp on the router. Do **not**
expose 8384 to the internet; reach the GUI from outside via VPN (headscale) or
an SSH tunnel.

## Backups

`./config` holds the **device private key** and all folder/share configuration.
Back it up (it is small); losing it means re-pairing every peer from scratch.
`./data` is synced content — its durability comes from the peers and the
dataset itself.

## Pitfalls

- **Permissions:** the container runs as PUID/PGID (default 1000). If the
  datasets are owned by another uid, `chown -R 1000:1000 config data` or set
  `PUID`/`PGID` in `.env` — otherwise Syncthing fails to write its config and
  index on startup.
- **Host-network port collisions:** nothing else on the host may bind 8384,
  22000, or 21027 (`ss -lntup | grep -E '8384|22000|21027'`). The sibling
  stacks use 5432/3306/18080, so there is no overlap today.
- **Two instances, one data dir:** never run a second Syncthing (container or
  otherwise) against the same `./data` folder — indexes will diverge.
- **Healthcheck vs GUI address:** the healthcheck probes
  `127.0.0.1:8384/rest/noauth/health`. If `STGUIADDRESS` is changed to another
  address/port, update the healthcheck to match or the container reports
  unhealthy while running fine.
- **Upgrades:** bump the pinned image tag deliberately (read the release
  notes), then `docker compose up -d` — config survives in `./config`.
