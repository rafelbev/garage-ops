# Camofox — Talos migration

Mirror of the k3s `camofox` deployment (`camofox-browser`, `ghcr.io/jo-inc/camofox-browser`
1.8.0), moved to Talos. The Talos deployment reuses the same env values, port (9377),
volume mount (`/home/node/.camofox`), and image version as the k3s source.

## What the migration does

| Aspect     | k3s (source)                                                                    | Talos (this app)                                |
| ---------- | ------------------------------------------------------------------------------- | ----------------------------------------------- |
| Deployment | `camofox-browser` (container `camofox-browser`)                                 | `camofox` (container `camofox`)                 |
| Image      | `ghcr.io/jo-inc/camofox-browser:latest`                                         | `ghcr.io/jo-inc/camofox-browser:1.8.0` (pinned) |
| PVC        | 5 Gi `truenas-nfs-dynamic`, RWO, host `10.0.0.21`                               | 5 Gi `truenas-iscsi`, RWO                       |
| Service    | LoadBalancer (Local) `172.20.0.136:9377`                                        | LoadBalancer (Local) `172.20.17.130:9377`       |
| Secret     | `camofox-secrets` (`CAMOFOX_API_KEY`)                                           | `camofox-secrets` (sops-encrypted, same key)    |
| ConfigMap  | `camofox-config` (`BROWSER_IDLE_TIMEOUT_MS`, `CAMOFOX_CRASH_REPORT_ENABLED`, …) | same values, verbatim                           |
| Strategy   | default (RollingUpdate)                                                         | `Recreate` (RWO + single replica)               |

The k3s source pod is deleted after the Talos side is healthy.

## Configuration

| Variable                       | Value     | Notes                                    |
| ------------------------------ | --------- | ---------------------------------------- |
| `BROWSER_IDLE_TIMEOUT_MS`      | `300000`  | copied verbatim                          |
| `CAMOFOX_CRASH_REPORT_ENABLED` | `false`   | copied verbatim                          |
| `CAMOFOX_PORT`                 | `9377`    | copied verbatim                          |
| `HANDLER_TIMEOUT_MS`           | `30000`   | copied verbatim                          |
| `MAX_SESSIONS`                 | `50`      | copied verbatim                          |
| `MAX_TABS_PER_SESSION`         | `10`      | copied verbatim                          |
| `SESSION_TIMEOUT_MS`           | `1800000` | copied verbatim                          |
| `CAMOFOX_API_KEY`              | (sops)    | the same 64-byte key from the k3s secret |

## Migration procedure (run once, out of band)

1. Merge this PR. Flux will not start the new app until the data is in place.
2. Flux provisions the new PVC (`camofox-data`, 5 Gi, `truenas-iscsi`).
3. Copy the k3s volume data into the new PVC (e.g. a helper pod mounting both
   volumes, `rsync -a` of `/home/node/.camofox/` over; then restart the pod).
4. Confirm the new pod is Ready and `/health` answers on the new VIP:
   `curl -H "x-api-key: <CAMOFOX_API_KEY>" http://172.20.17.130:9377/health` → 200
5. Delete the k3s `camofox-browser` deployment + PVC (after the Talos side is proven).

## Verification checklist

- [ ] `kubectl get pods -n camofox` → 1/1 Ready
- [ ] `kubectl get pvc -n camofox` → Bound
- [ ] `curl -H "x-api-key: <CAMOFOX_API_KEY>" http://172.20.17.130:9377/health` → 200
- [ ] Flux `ks camofox` → Ready
