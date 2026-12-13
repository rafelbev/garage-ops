# Velero Backup Support

Velero provides cluster-wide backup/restore of Kubernetes resources and persistent volumes,
storing backups in TrueNAS 27 native S3 object storage (bucket `backups`).

## What is backed up

- All namespaces **except** media-bearing namespaces (`audiobookshelf`, `readarr`).
- Media lives on TrueNAS NFS and is better backed up at the storage layer, not via Velero.
- Config/state PVCs are backed up daily at 03:00, retaining 7 backups.

## TrueNAS side (one-time, already done)

1. S3 service enabled on TrueNAS 27 (Shares → Object Storage (S3) Buckets → Config Service),
   fronted by **`https://s3.intranet.neo-tix.com`** (TLS on 443, valid Let's Encrypt cert
   `*.intranet.neo-tix.com` — auto-renews with the UI certificate).
2. Bucket **`backups`** created (Shares → Object Storage (S3) Buckets).
3. An **S3 access key** created (Credentials → S3 Access Keys → Add). The key belongs to a
   TrueNAS user account, and that account must have access to the `backups` bucket — be the
   bucket **Owner** or hold a **Read/Write grant** on it. The secret access key is shown
   once, in the dialog after creation.

## Cluster side

The credentials secret `velero-s3-credentials` is **sops-managed and committed** in this
app dir (`secret.sops.yaml`, key `cloud`, AWS-plugin INI format):

```ini
[default]
aws_access_key_id=<access-key>
aws_secret_access_key=<secret-key>
```

To rotate credentials: decrypt the file, update the two values, re-encrypt in place
(`sops --decrypt --in-place` → edit → `sops --encrypt --in-place`), commit, push.

Push — Flux decrypts and applies the secret, then the HelmRelease; the chart renders the
`velero-daily` Schedule CR from `values.schedules`.

## Verification

```bash
kubectl -n velero get backupstoragelocation   # PHASE should be Available
kubectl -n velero get schedule                # velero-velero-daily, SCHEDULED
# manual backup (velero CLI, or apply a velero.io/v1 Backup CR via kubectl):
velero backup create manual-test
velero backup describe manual-test
```

## Restore

```bash
velero restore create --from-backup <backup-name> --namespace <ns>
```

## Pitfalls

- **Chart 12.x values schema**: `backupStorageLocation` lives under `configuration:` and is
  a **list** (`configuration.backupStorageLocation: [{...}]`). A top-level
  `backupStorageLocation:` key is silently ignored — Velero deploys with **no** backup
  storage location and every backup fails. Validate with `helm template` against the
  pulled chart before landing values changes.
- **TLS endpoint**: `s3.intranet.neo-tix.com` serves S3 on 443 with a valid Let's Encrypt
  wildcard cert, so `s3Url` is `https://` with no cert verification skipped. If the cert
  ever becomes self-signed, add a CA bundle (`caCertRef`) or `insecureSkipTLSVerify` to the
  BSL config.
- **Region**: TrueNAS S3 accepts any region; `us-east-1` is used for SigV4 signing.
- **Path-style**: TrueNAS requires path-style access (`s3ForcePathStyle: "true"`).
- **Access key user**: requests signed with an access key run as that key's TrueNAS user;
  the user needs Owner or a Read/Write grant on the `backups` bucket, otherwise requests
  fail with AccessDenied.
- **Media not backed up by Velero**: media is on TrueNAS NFS — back it up at the storage
  layer. If a new app with media is added, add it to
  `schedules.velero-daily.template.excludedNamespaces`.
- **No standalone Velero CRs in the app dir**: a `BackupSchedule`/`Schedule` CR placed in
  the app directory deadlocks the first apply — its CRD does not exist until the chart
  installs, so apply-time dry-run validation fails before the HelmRelease is ever applied
  (observed live 2026-12-13). Use the chart's `schedules:` values instead; the chart
  renders Schedule CRs only after the CRDs exist.
