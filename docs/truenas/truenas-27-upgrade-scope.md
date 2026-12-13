# TrueNAS 27.0.0 Upgrade — Scope & CSI Provisioner Compatibility Validation

Validated 2026-12-13 against TrueNAS 27.0.0 release notes (GA 2026-12-08), the
TrueNAS 27 deprecations page, the TrueNAS 27.0 API reference (api.truenas.com),
and the truenas/truenas-csi source at tag `v1.4.0`.

Current state: fileserver (172.20.17.150 primary/data, 172.20.17.17 management
VLAN — `fileserver.intranet.neo-tix.com` resolves to the management-VLAN IP)
runs **TrueNAS 25.10.6**; the Talos cluster consumes it via the `truenas-csi`
HelmRelease (chart **1.4.0**, image `ghcr.io/truenas/truenas-csi:v1.4.0` — the
latest chart and driver release).

## Verdict

**The CSI provisioner supports TrueNAS 27.0.0. No garage-ops manifest changes
are needed for the upgrade.** The headline 27 breaking change (REST API
removal) does not affect it: the driver speaks **only** the WebSocket JSON-RPC
2.0 API (`pkg/client/client.go`, `pkg/client/apiversion.go` — no REST calls
anywhere in the codebase), and every API method it calls exists in the
TrueNAS 27.0 API.

## Method-level audit (driver v1.4.0 → TrueNAS 27.0 API)

All 61 API methods the driver invokes were checked against the v27.0 API
reference; **all present**. Subsystems:

| Subsystem | Methods used                                                                                                          | Status in 27.0                                             |
| --------- | --------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| Auth      | `auth.login_with_api_key`                                                                                             | Present; **deprecated in 27, removed in 28** — fine for 27 |
| Core      | `core.ping`, `core.get_jobs`, `core.bulk`                                                                             | Present                                                    |
| ZFS       | `pool.dataset.*`, `pool.query`, `pool.snapshot.*`, `pool.snapshottask.*`, `zfs.resource.query`                        | Present                                                    |
| NFS       | `sharing.nfs.*`                                                                                                       | Present                                                    |
| iSCSI     | `iscsi.extent.*`, `iscsi.target*.*`, `iscsi.auth.*`, `iscsi.initiator.*`, `iscsi.portal.query`, `iscsi.global.config` | Present                                                    |
| NVMe-oF   | `nvmet.*`                                                                                                             | Present (unused by our storage classes)                    |

Methods **removed in 27** (`pool.is_upgraded`, `pool.ddt_prefetch`,
`app.delete` `force_remove_ix_volumes`) are **not used** by the driver.

Driver-maintainer confirmation: the post-v1.4.0 commit `1cf3f90` (2026-11-03)
gates `zfs.resource.list` on servers advertising API v28.0.0 and explicitly
"keep[s] the old one for 25.10 and 27" — i.e. v1.4.0's method set is correct
for 27. That fix is unreleased and only matters for TrueNAS 28.

### The one residual assumption

The driver's preflight (`verifyAndPinAPIVersion`) requires the server's
`/api/versions` endpoint to list **`v25.10.0`** (exact match) before it will
connect. TrueNAS serves older API versions alongside newer ones (upstream test
fixtures show `["v25.10.0","v27.0.0"]`; the docs hub still publishes 25.10/25.04
API references next to 27), so this passes on 27. If it ever failed, the driver
fails **loudly** (`ErrUnsupportedAPIVersion` in pod logs), not silently — no
data risk, just a stuck provisioner until the driver is updated.

## Breaking-change impact assessment (25.10 → 27)

| Breaking change                                 | Impact here                                                                                                                                                                                                                       | Evidence              |
| ----------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------- |
| REST API removed                                | **None** — CSI driver is WebSocket-only; no other TrueNAS API consumer found in this repo (repo-wide grep: only the truenas-csi HelmRelease + docs). Re-check any external scripts/automations outside the repo before upgrading. | source audit above    |
| 2FA token intervals (only 30/60 s)              | **None** — verified via read-only API probe: `twofactor_auth_configured: false` for every account (root included).                                                                                                                | live probe 2026-12-13 |
| Legacy VMs (Instances screen) not migrated      | **None** — `GET /api/v2.0/vm/` returns `[]`; no VMs exist.                                                                                                                                                                        | live probe 2026-12-13 |
| `pool.is_upgraded`, `pool.ddt_prefetch` removed | None — unused by driver.                                                                                                                                                                                                          | method audit          |
| `auth.login*` deprecated (removed in 28)        | None for 27; **driver update required before any move to 28** (upstream migration to `auth.login_ex` incomplete).                                                                                                                 | deprecations page     |
| Pool scrub methods deprecated                   | None — unused.                                                                                                                                                                                                                    | method audit          |

## What the upgrade does affect

- **Storage downtime window**: the upgrade reboots the fileserver. During the
  window all 33 `truenas-iscsi` and 3 `truenas-nfs` PVs lose backing storage
  (hard NFS mounts stall and resume; iSCSI sessions drop and open-iscsi
  reconnects; the CSI driver's WebSocket client reconnects). Expect transient
  I/O errors/timeouts in workloads with PVCs; most self-recover. Plan a
  maintenance window (~30–60 min including reboots).
- **Docker compose stacks on the fileserver** (dockge-managed; repo
  `migration/` stacks: syncthing, mysql, phpipam, database-consolidation):
  containers migrate automatically from 25.10 in 27; Docker Engine moves to
  29.9.2. Verify each stack after the upgrade.
- **ZFS/kernel**: OpenZFS 2.4, kernel 6.18. New pool feature flags
  (`block_cloning_endian`, `physical_rewrite` read-only compatible;
  `dynamic_gang_header` manual). Once enabled, pools cannot be imported by
  older TrueNAS — a boot-environment rollback does **not** undo pool feature
  flags. Don't enable `dynamic_gang_header` unless needed.
- **API keys survive the upgrade** (config is preserved); SCRAM is optional.
  The existing sops secret key stays valid — no rotation needed for 27.

## Upgrade path

Documented recommendation: update to the latest maintenance release of the
current major first, then jump majors:

1. 25.10.6 → **25.10.8** (latest 25.10 maintenance, 2026-11-05), reboot,
   sanity-check services + CSI pods reconnect.
2. 25.10.8 → **27.0.0** via the Update screen.

Risk note: 27.0.0 GA'd 2026-12-08 (5 days before this validation) and the
software-status page tiers it as **Early Adopter** (General = 25.10.8).
Upgrading now is reasonable for a homelab; waiting for 27.0.1 is the
conservative option.

## Preparation checklist (before the upgrade)

- [x] Legacy VMs: none (verified).
- [x] 2FA intervals: not configured (verified).
- [x] REST API consumers: none found in repo (CSI is WebSocket); confirm no
      external scripts/automations call the fileserver REST API.
- [ ] Export the TrueNAS config file (System → Advanced → Save/Export config).
- [ ] Optional: ZFS snapshot/replication of the `storage` pool off-box.
- [ ] Apply 25.10.8 first, verify, then 27.0.0.
- [ ] No garage-ops manifest changes required.

## Post-upgrade verification

1. Web UI and SSH logins work (27.0.0 includes the post-upgrade
   `PAM_SESSION_ERR` fix).
2. `curl -sk https://fileserver.intranet.neo-tix.com/api/versions` lists
   `v27.0.0` (and still `v25.10.0`).
3. CSI controller/node pods: no `ErrUnsupportedAPIVersion`; log line
   "Verified TrueNAS meets the minimum API version".
4. All PVCs bound and consumers healthy: `kubectl get pvc -A` (33 iscsi +
   3 nfs bound), spot-check app pods Running.
5. End-to-end provisioning test: create a test PVC on both `truenas-iscsi`
   and `truenas-nfs`, write data, delete — proves create/delete paths on 27.
6. NFS mounts present on nodes; iSCSI sessions re-established (no
   `FailedAttachVolume` events).
7. dockge compose stacks up (syncthing, mysql, phpipam, …).
8. iSCSI targets for CSI volumes visible in the TrueNAS UI (naming unchanged).

## Rollback

- OS level: boot-environment rollback to the pre-upgrade BE (25.10.6).
- Config: restore the exported config file if the upgrade altered settings.
- Caveat: pool feature flags enabled during the 27 upgrade are not reverted
  by a BE rollback.

## Future: TrueNAS 28

Chart/driver 1.4.0 will **break on 28** (renamed `zfs.resource.query` →
`zfs.resource.list`; removed `auth.login_with_api_key`). Upstream master has
the `zfs.resource.list` gate (merged 2026-11-03, unreleased); the
`auth.login_ex` migration is not done yet. Track truenas-csi releases before
any 28 upgrade.
