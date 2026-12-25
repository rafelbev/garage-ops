# pgAdmin — Talos migration

Mirror of the k3s `pgadmin-pgadmin4` deployment (`docker.io/dpage/pgadmin4:8.10`)
in the k3s `postgresql` namespace, moved to Talos. The k3s databases stay in place
— pgadmin is just the web admin UI, and it points at the same clusters.

## What the migration does

| Aspect          | k3s (source)                                                                                           | Talos (this app)                                                         |
| --------------- | ------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------ |
| Deployment      | `pgadmin-pgadmin4` (helm chart `pgadmin4-1.28.0`)                                                      | `pgadmin` (deployment, same image + tag)                                 |
| PVC             | 10 Gi `local-path`, RWO                                                                                | 10 Gi `truenas-iscsi`, RWO                                               |
| Service         | ClusterIP `10.43.93.183`                                                                               | ClusterIP (envoy-external routes to it)                                  |
| External access | nginx ingress `pgadmin.cloud.neo-tix.com` (cluster IP LB)                                              | HTTPRoute `pgadmin.garage.neo-tix.com` on envoy-external, authelia-gated |
| Secret          | `pgadmin-pgadmin4` (`password`)                                                                        | `pgadmin-secrets` (sops-encrypted, same value)                           |
| Env             | `PGADMIN_DEFAULT_EMAIL`, `PGADMIN_DEFAULT_PASSWORD`, `PGADMIN_CONFIG_ENHANCED_COOKIE_PROTECTION=False` | same                                                                     |
| Strategy        | `RollingUpdate`                                                                                        | `Recreate` (RWO + single replica)                                        |

The k3s source is deleted once the Talos side is healthy.

## Configuration

| Variable                                    | Value                 | Notes                                                                                                    |
| ------------------------------------------- | --------------------- | -------------------------------------------------------------------------------------------------------- |
| `PGADMIN_DEFAULT_EMAIL`                     | `raphael@neo-tix.com` | copied verbatim                                                                                          |
| `PGADMIN_DEFAULT_PASSWORD`                  | (sops)                | same `password` value as the k3s secret                                                                  |
| `PGADMIN_CONFIG_ENHANCED_COOKIE_PROTECTION` | `False`               | copied verbatim                                                                                          |
| `PGADMIN_DISABLE_POSTFIX`                   | `true`                | deliberate (2026-12-25): container does not start Postfix; password-reset mail feature disabled (unused) |

## Migration procedure (run once, out of band)

1. Merge this PR. Flux provisions the new PVC (`pgadmin-data`, 10 Gi,
   `truenas-iscsi`).
2. Scale the new deployment to 0. Copy the k3s volume data over (helper pod
   mounting both volumes, `rsync -a` of `/var/lib/pgadmin/` over), then chown
   to 5050:5050.
3. Scale the new deployment back to 1. First boot may already recognize the
   copied data (server registrations are inside the volume) — the
   `pgadmin-data` volume carries the saved server list pointing at the k3s
   `postgresql-external` LoadBalancer (`172.20.0.121:5432`), which stays
   reachable from the Talos cluster's L2. **Verify the server entry still
   resolves after the first boot**; if the volume needs re-wiring, edit it
   in place (pgadmin's UI or the `/var/lib/pgadmin/servers.json` / config file).
4. Confirm the new pod is Ready and `pgadmin.garage.neo-tix.com` answers via
   the external gateway (authelia login).
5. Delete the k3s `pgadmin-pgadmin4` deployment, service, ingress and PVC
   (after the Talos side is proven). The k3s `postgresql` namespace itself
   is **not** deleted — the databases live there.

## Follow-ups (not in this PR)

- **DNS**: `pgadmin.garage.neo-tix.com` must resolve to the external gateway
  VIP (172.20.17.137) — same pattern as the other `*.garage.neo-tix.com` apps.
  Until then the old `pgadmin.cloud.neo-tix.com` record (and its TLS secret)
  is dead.
- **Auth hardening**: the pgadmin instance is now behind the authelia ext-authz
  gateway. Confirm that works from a browser (login redirect → dashboard).

## Verification checklist

- [ ] `kubectl get pods -n pgadmin` → 1/1 Ready
- [ ] `kubectl get pvc -n pgadmin` → Bound
- [ ] `kubectl get httproute -n network | grep pgadmin` → Ready
- [ ] `curl -I` on the new VIP/ingress → 200/302 via authelia
- [ ] Browser: authelia login → pgadmin UI → server entry shows the k3s
      `postgresql-external` database as connected
