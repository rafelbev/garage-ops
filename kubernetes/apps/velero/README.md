# Velero Backup Support

Velero provides cluster-wide backup/restore of Kubernetes resources and persistent volumes,
storing backups in TrueNAS (S3-compatible object storage).

## What is backed up

- All namespaces **except** media-bearing namespaces (`audiobookshelf`, `readarr`).
- Media lives on TrueNAS NFS and is better backed up at the storage layer, not via Velero.
- Config/state PVCs are backed up daily at 03:00, retaining 7 backups.

## Setup (one-time, before first Flux apply)

The HelmRelease references a pre-existing secret `velero-s3-credentials` (sops-managed).
It must exist in the `velero` namespace before Flux can apply the HelmRelease.

1. Enable the **S3 service** on TrueNAS (Services → S3) and create a bucket named
   `velero-backups`.
2. Create an S3 access key/secret in TrueNAS (Services → S3 → Credentials).
3. Build the Velero cloud credentials file. For the AWS plugin, the file looks like:

    ```ini
    [default]
    aws_access_key_id=<access-key>
    aws_secret_access_key=<secret-key>
    ```

4. Create the secret. Either:
    - Use `sops` to encrypt a `.sops.yaml` (follow the repo pattern — see `truenas-csi/app/secret.sops.yaml`),
      or
    - Create it manually:

    ```bash
    kubectl -n velero create secret generic velero-s3-credentials \
      --from-literal=cloud="$(cat cloud-file.txt)"
    ```

5. Push — Flux will apply the HelmRelease and BackupSchedule.

## Verification

```bash
kubectl -n velero get backupstoragelocation
kubectl -n velero get backupschedule
velero backup create manual-test --include-namespaces velero
velero backup describe manual-test
```

## Restore

```bash
velero restore create --from-backup <backup-name> --namespace <ns>
```

## Pitfalls

- **Self-signed cert**: TrueNAS uses a self-signed cert, so `insecureSkipTLSVerify: true` is set.
  For stricter security, configure a CA bundle instead (see Velero docs).
- **S3 path-style**: TrueNAS requires path-style access (`s3ForcePathStyle: true`).
- **Media not backed up by Velero**: media is on TrueNAS NFS — back it up at the storage layer.
- **Secret is not in git**: `velero-s3-credentials` is created manually and is not committed.
  Do not commit real credentials.
- **BackupSchedule excludes media namespaces**: if a new app with media is added, add it to
  `excludeNamespaces`.
