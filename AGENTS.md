# AGENTS.md — garage-ops

This document provides guidance for AI agents (Goose, Opencode, etc.) working on the garage-ops repository. It captures operational knowledge, common pitfalls, and best practices derived from real incidents and upgrades.

## How to Use This Document

### Goose AI Agent

When working on this repository with Goose, reference this AGENTS.md file for:

- Understanding the project structure and tooling
- Following the correct procedures for Talos and Kubernetes operations
- Avoiding common pitfalls documented from past incidents
- Understanding the Flux GitOps workflow

Goose will automatically load this file when working in the repository root.

### Opencode

For Opencode, reference this AGENTS.md file as the primary context document. Include it in your system prompt or context when working on garage-ops tasks.

### General Guidelines

- **Always check Flux status** before and after making changes
- **Never commit unencrypted secrets** to git
- **Preview changes** before applying to the cluster
- **Test in a non-production environment** when possible
- **Document changes** in commit messages and PR descriptions
- **Worktree files**: Uncommitted files (age key, talosconfig, etc.) live in the main worktree, not in task-specific worktrees. Check there first when files are missing.

## Agent Division of Labor

This project uses two AI agents with distinct responsibilities. Use the right agent for the right task.

### Use Hermes (linus) for:

| Task                             | Example                                             |
| -------------------------------- | --------------------------------------------------- |
| Cluster inspection               | `kubectl get pods -n <app> -o wide` on k3s or Talos |
| Planning and task breakdown      | Assessing a migration, identifying gaps             |
| Communication with both clusters | kubectl, talosctl, just commands                    |
| Migration execution              | Running migration scripts, transferring config      |
| Flux status and debugging        | `flux get ks -A`, checking pod logs, events         |
| PR management                    | Creating PRs, updating descriptions, merging        |
| Architectural decisions          | Storage class choices, domain patterns              |
| Reviewing Goose's work           | Inspecting git diff, verifying constraints          |
| Documentation updates            | Amending AGENTS.md with learnings                   |

### Use Goose for:

| Task                     | Example                                                |
| ------------------------ | ------------------------------------------------------ |
| Writing manifests        | Creating deployment.yaml, service.yaml, httproute.yaml |
| Editing existing files   | Patching values, updating configurations               |
| Running pre-commit hooks | format-yaml, format-markdown, etc.                     |
| Local commits            | `git add` and `git commit` on the feature branch       |
| Code implementation      | Translating a clear spec into working code             |

### Workflow: Hermes Orchestrates, Goose Codes

For tasks like cluster migrations:

1. **Hermes inspects** the source deployment on k3s
2. **Hermes plans** the migration and identifies constraints
3. **Hermes delegates** to Goose with specific instructions
4. **Goose writes** the manifests and commits locally
5. **Hermes reviews** the changes (git diff, file inspection)
6. **Hermes pushes** and manages the PR
7. **Hermes executes** the migration (config transfer)
8. **Hermes verifies** the result on Talos

### Communication with Goose

```bash
# Find the Goose terminal
orca terminal list --json
# Look for agentIdentity: "goose", note the handle

# Send a task
orca terminal send --terminal <handle> --text "Your task" --enter

# Wait for completion
orca terminal wait --terminal <handle> --for tui-idle --timeout-ms 300000

# Read the result
orca terminal read --terminal <handle> --screen --limit 50
```

**Note:** Avoid backticks in messages to Goose — they are interpreted as shell commands.

## Agent Division of Labor

This project uses two AI agents with distinct responsibilities. Use the right agent for the right task.

### Use Hermes (linus) for:

| Task                             | Example                                             |
| -------------------------------- | --------------------------------------------------- |
| Cluster inspection               | `kubectl get pods -n <app> -o wide` on k3s or Talos |
| Planning and task breakdown      | Assessing a migration, identifying gaps             |
| Communication with both clusters | kubectl, talosctl, just commands                    |
| Migration execution              | Running migration scripts, transferring config      |
| Flux status and debugging        | `flux get ks -A`, checking pod logs, events         |
| PR management                    | Creating PRs, updating descriptions, merging        |
| Architectural decisions          | Storage class choices, domain patterns              |
| Reviewing Goose's work           | Inspecting git diff, verifying constraints          |
| Documentation updates            | Amending AGENTS.md with learnings                   |

### Use Goose for:

| Task                     | Example                                                |
| ------------------------ | ------------------------------------------------------ |
| Writing manifests        | Creating deployment.yaml, service.yaml, httproute.yaml |
| Editing existing files   | Patching values, updating configurations               |
| Running pre-commit hooks | format-yaml, format-markdown, etc.                     |
| Local commits            | `git add` and `git commit` on the feature branch       |
| Code implementation      | Translating a clear spec into working code             |

### Workflow: Hermes Orchestrates, Goose Codes

For tasks like cluster migrations:

1. **Hermes inspects** the source deployment on k3s
2. **Hermes plans** the migration and identifies constraints
3. **Hermes delegates** to Goose with specific instructions
4. **Goose writes** the manifests and commits locally
5. **Hermes reviews** the changes (git diff, file inspection)
6. **Hermes pushes** and manages the PR
7. **Hermes executes** the migration (config transfer)
8. **Hermes verifies** the result on Talos

### Communication with Goose

```bash
# Find the Goose terminal
orca terminal list --json
# Look for agentIdentity: "goose", note the handle

# Send a task
orca terminal send --terminal <handle> --text "Your task" --enter

# Wait for completion
orca terminal wait --terminal <handle> --for tui-idle --timeout-ms 300000

# Read the result
orca terminal read --terminal <handle> --screen --limit 50
```

**Note:** Avoid backticks in messages to Goose — they are interpreted as shell commands.

## Pull Request Guidelines

### Branching

- **Never create or push changes directly to `main`**
- Always work on a feature/fix branch: `git checkout -b <type>/<description>`
    - Examples: `fix/upgrade-k8s-1.37.0`, `feat/add-storage-support`, `chore/update-dns`
- Push your branch and create a PR against `main`
- **Squash merge awareness**: When a PR is squash-merged, the original branch is no longer a valid base for follow-up PRs (it will have merge conflicts). Before pushing follow-up changes, check if the previous PR was squash-merged. If so, create a new branch from `main` for the new PR instead of reusing the old branch.

### Documentation Requirements

Before opening a PR, you **must** include documentation with your findings so that future agents and humans don't have to rediscover the architecture, requirements, configuration, and pitfalls.

**For fixes:**

- Amend existing documentation to reflect the fix
- Update any outdated procedures or warnings
- Document the root cause and the solution

**For features:**

- Add new documentation sections as needed
- Update existing documentation to reference the new feature
- Include configuration examples and usage instructions

**Consolidation over duplication:**

- If documentation already exists for the area you're working on, **consolidate** rather than creating new conflicting documents
- Fix: amend the existing doc
- Feature: add to the existing doc
- Avoid creating multiple docs that cover the same topic

### PR Checklist

- [ ] Changes are on a feature/fix branch (not `main`)
- [ ] Existing documentation has been reviewed and consolidated
- [ ] New documentation includes architecture, requirements, configuration, and pitfalls
- [ ] Documentation is consistent with existing docs (no contradictions)
- [ ] Flux status checked before and after changes
- [ ] Changes tested in non-production environment when possible

## Project Overview

A single Kubernetes cluster running on **Talos Linux** (v1.14.1) with **Kubernetes** (v1.37.0), managed via:

- **topf** — Talos configuration management (templates + patches)
- **Flux** — GitOps sync from this repository
- **SOPS + age** — Secret encryption
- **just** — Task runner (`justfile`)
- **mise** — Tool version management (`.mise/config.toml`)

Cluster: 3 control-plane nodes (also run workloads), no dedicated workers.

## Repository Structure

```
talos/
  topf.yaml           # Node inventory, versions, kernel modules
  secrets.sops.yaml   # Talos cluster secrets (encrypted)
  all/                # Patches applied to every node
  control-plane/      # Control-plane-only patches
  node/<hostname>/    # Per-node patches
kubernetes/
  apps/<app>/         # One directory per application
    kustomization.yaml
    namespace.yaml
    <app>/ks.yaml     # Flux Kustomization
    <app>/app/        # HelmRelease or manifests
  components/sops/    # Shared sops-encrypted secrets
  flux/cluster/ks.yaml # Top-level Flux Kustomization
bootstrap/
  mod.just            # Bootstrap recipes
  helmfile/           # Initial Flux bootstrap via helmfile
```

## Tooling Quick Reference

| Task                             | Command                          |
| -------------------------------- | -------------------------------- |
| List all just recipes            | `just`                           |
| Apply Talos config (all nodes)   | `just talos apply`               |
| Apply Talos config (single node) | `just talos apply-node <node>`   |
| Preview Talos config changes     | `just talos diff`                |
| Render Talos configs             | `just talos render`              |
| Upgrade Talos (all nodes)        | `just talos upgrade`             |
| Upgrade Talos (single node)      | `just talos upgrade-node <node>` |
| Upgrade Kubernetes               | `just talos upgrade-k8s`         |
| Reset cluster (destructive)      | `just talos reset`               |
| Force Flux sync                  | `just kube reconcile`            |
| Bootstrap Talos                  | `just bootstrap talos`           |
| Bootstrap apps                   | `just bootstrap apps`            |

## Use Case 1: Talos Operations (Updates, Upgrades, Modules)

### Updating Talos Node Configuration

1. **Modify patches** in `talos/all/`, `talos/control-plane/`, or `talos/node/<hostname>/`
2. **Preview** changes: `just talos diff`
3. **Apply** to nodes: `just talos apply` (all) or `just talos apply-node <node>`
4. Push changes to git — Flux will reconcile

**Pitfall**: Some configuration changes require both `apply` AND `upgrade` (e.g., kernel modules). The `apply` command updates the config stored on the node, but the node must reboot or be upgraded for the changes to take effect.

### Upgrading Talos Version

1. Update `talosVersion` in `talos/topf.yaml`
2. Update `talosctl` and installer versions in `.mise/config.toml` to match
3. Run `mise install` to update local tooling
4. Run `just talos upgrade` (upgrades all nodes one at a time)
5. Push changes to git

**Pitfalls**:

- **Version compatibility**: Talos and Kubernetes versions must be compatible. Check the [Talos versioning docs](https://www.talos.dev/latest/versioning/).
- **Deprecated patches**: When upgrading Talos, check release notes for deprecated configuration options. Example: `admissionControl` patch was removed in Talos 1.14.1 (PR #40).
- **Schematic changes**: If the upgrade changes the default schematic, you may need to create a new schematic at [factory.talos.dev](https://factory.talos.dev) and update the `schematicId` in `topf.yaml`.

### Adding Kernel Modules

1. Add module names to each node's `data.kernelModules` array in `talos/topf.yaml`
2. The `talos/all/61-kernel-modules.yaml.tpl` patch automatically generates the machine config
3. **Create a new schematic** at [factory.talos.dev](https://factory.talos.dev) that includes the required kernel modules
4. Update `schematicId` in `topf.yaml` for all nodes
5. Run `just talos upgrade` to apply the new schematic

**Pitfalls**:

- **Default schematic lacks modules**: The default Talos schematic does NOT include iSCSI modules (iscsi_tcp, libiscsi, libiscsi_tcp, scsi_transport_iscsi). A custom schematic is required.
- **Never omit existing modules**: When creating a new schematic, include ALL previously required modules. See `talos/SPECIFICATION.md` for the complete list.
- **Node reboot required**: Kernel module changes require node reboot.
- **Rollback plan**: Keep the old schematic ID available for rollback.

### Adding System Extensions

1. Create a new schematic at [factory.talos.dev](https://factory.talos.dev) with the required system extensions
2. Update `schematicId` in `topf.yaml` for all nodes
3. Run `just talos upgrade`

## Use Case 1b: Rejoining a Reset Control-Plane Node

A CP node that was reset (especially a full/PERSISTENT reset) comes back with a
**regenerated machine identity and CA**. The stale etcd member must be removed
first, then the node re-applies its config and rejoins the raft group. Recovered
from the cluster-1 reset incident (2026-10).

### Procedure

1. **Remove the stale etcd member** from a healthy node (never from the broken one):
    ```bash
    talosctl etcd remove-member <stale-member-id> -n <healthy-node>
    ```
    Confirm the raft group has N-1 live members: `talosctl etcd members -n <healthy-node>`.
2. **Take a safety etcd snapshot** before any join work (rollback path).
3. **Render the node config** with `just talos render` (v1.14 document-based schema).
4. **Apply + reboot** (NOT another reset):
    ```bash
    talosctl apply-config --talosconfig <cfg> --nodes <ip> -f <rendered>
    talosctl reboot --nodes <ip>
    ```
    On a configured node, mTLS with the existing talosconfig works even after a full
    reset (the rejoining node presents the cluster CA) — `--insecure` is only for
    maintenance-mode nodes.
5. **Watch the boot** — a fresh boot takes a few minutes; kubelet/etcd/trustd not
   running yet is normal. Check forward progress:
    ```bash
    talosctl get machinestatus --nodes <ip> -o yaml   # stage, ready, created/updated
    ```
    `updated` frozen for many minutes at `stage: booting` = stuck, not "still booting".
6. **Verify the join**:
    ```bash
    kubectl get nodes                        # node Ready
    talosctl etcd members -n <healthy-node>  # 3 members, new ID for the rejoined node
    ```

### Pitfalls

- **`machine.files` can only write to `/var` in v1.14.** A `files` entry targeting
  `/etc/...` (PERSISTENT partition) fails the `writeUserFiles` boot task with
  `create operation not allowed outside of /var`. That failure blocks the entire
  boot: `unattended install` never finishes → CRI/sandboxd never register →
  kubelet/etcd/trustd never start → node stuck at `stage: booting` with
  `Kubelet: Unhealthy` while `apid` is healthy. Fix: drop the `/etc` file entries
  and re-apply + reboot. (The `/etc/iscsi/initiatorname.iscsi` file is created by
  the iSCSI system extension at boot, not by `files`.)
- **Don't pile on resets.** A second full reset regenerates the CA again and you
  lose observability. Only EPHEMERAL wipes if truly needed.

## Use Case 1c: GPU Worker Node (cluster-4) and DRA DeviceClass

The GPU-capable worker `cluster-4` (172.20.17.197, Proxmox VM, nocloud image,
RTX 2080Ti PCI passthrough) exposes its NVIDIA GPU through
[Dynamic Resource Allocation](https://kubernetes.io/docs/concepts/resource-management/dynamic-resource-allocation/)
— **no device plugin, no NVIDIA GPU Operator**.

### Architecture

- **Driver + toolkit come from Talos system extensions**, baked into a custom
  schematic (see `talos/SPECIFICATION.md`):
    - `siderolabs/nonfree-kmod-nvidia-lts` — kernel modules (nvidia, nvidia_uvm,
      nvidia_drm, nvidia_modeset)
    - `siderolabs/nvidia-container-toolkit-lts` — userspace driver/toolkit
    - plus `iscsi-tools` and `qemu-guest-agent`, matching the other schematics
- The NVIDIA driver registers with the kubelet as a DRA driver and publishes
  the GPU in a `ResourceSlice` (apiGroup `resource.k8s.io`).
- **`DeviceClass` `gpu`** (`kubernetes/apps/gpu-deviceclass/`) selects the
  device by its driver (`device.driver == "nvidia.com/gpu"`) and sets
  `extendedResourceName: nvidia.com/gpu`, so pods can keep the classic
  `resources.limits: {nvidia.com/gpu: 1}` syntax while allocation is
  handled by DRA (Kubernetes >= 1.36).
- **Node label `gpu-capable: "true"`** is set via
  `KubeNodeConfig.labels` in `talos/node/cluster-4/50-gpu-label.yaml`, so
  workloads can also select the node plainly.

### Requesting a GPU

```yaml
resources:
    limits:
        nvidia.com/gpu: 1
```

or an explicit DRA claim (`resourceClaims` + `resources.resources` on the
container) — see `kubernetes/apps/gpu-deviceclass/README.md`.

### Verification

```bash
kubectl get deviceslices          # driver, pool, device name, labels
kubectl get deviceclass gpu -o yaml
kubectl get resourceclaim -A
# on the node: nvidia-smi
```

### Pitfalls

- **The DeviceClass v1 selector is CEL-only, and CEL only sees
  `device.driver` and `device.name`.** `spec.selectors[].label` existed in
  v1beta1 but was removed in `resource.k8s.io/v1`, and device _labels_
  (e.g. `nvidia.com/gpu.product`) are **not** exposed to v1 CEL — a selector
  like `device.labels[...]` fails server-side validation. Select by driver:
  `device.driver == "nvidia.com/gpu"`.
- **If a second GPU type is added later**, the driver-wide selector will
  match both; add a separate DeviceClass per type and select by
  `device.name` (the driver publishes per-device names).
- **Don't add the GPU Operator for this node.** Its driver and toolkit
  components would conflict with the Sidero extensions. Only add it if the
  legacy device-plugin path is ever needed.
- **Schematic must carry all modules**: when re-creating the schematic,
  include the iSCSI modules too — see `talos/SPECIFICATION.md`.

## Use Case 2: Upgrading Kubernetes

1. Update `kubernetesVersion` in `talos/topf.yaml`
2. Verify Talos version supports the target Kubernetes version
3. Run `just talos upgrade-k8s`
4. Push changes to git

**Pitfalls**:

- **Talos version first**: If the target Kubernetes version requires a newer Talos version, upgrade Talos first (Use Case 1), then upgrade Kubernetes.
- **Helm chart compatibility**: After Kubernetes upgrade, verify all Helm charts are compatible. Renovate may have already opened PRs for chart updates.
- **CRD changes**: Some Kubernetes upgrades introduce CRD changes. Check for breaking changes in Flux, Cilium, and other operators.
- **Rolling upgrade**: `talosctl upgrade-k8s` performs a rolling upgrade. Monitor with `kubectl get pods --all-namespaces --watch`.

## Use Case 3: Installing a New Application (Helm Chart)

### Standard Pattern

Create a directory structure for the application:

```
kubernetes/apps/<app-name>/
  kustomization.yaml
  namespace.yaml
  <app-name>/
    ks.yaml
    app/
      kustomization.yaml
      helmrelease.yaml
      helmrepository.yaml  (if not using Flux's built-in)
```

### Example: Adding a New App

1. **Create namespace and kustomization**:

```yaml
# kubernetes/apps/<app-name>/namespace.yaml
apiVersion: v1
kind: Namespace
metadata:
    name: <app-name>
```

```yaml
# kubernetes/apps/<app-name>/kustomization.yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: <app-name>
components:
    - ../../components/sops
resources:
    - ./namespace.yaml
    - ./<app-name>/ks.yaml
```

2. **Create Flux Kustomization**:

```yaml
# kubernetes/apps/<app-name>/<app-name>/ks.yaml
apiVersion: kustomize.toolkit.fluxcd.io/v1
kind: Kustomization
metadata:
    name: <app-name>
spec:
    healthChecks:
        - apiVersion: helm.toolkit.fluxcd.io/v2
          kind: HelmRelease
          name: <app-name>
          namespace: <app-name>
    interval: 1h
    path: ./kubernetes/apps/<app-name>/<app-name>/app
    postBuild:
        substituteFrom:
            - name: cluster-secrets
              kind: Secret
    prune: true
    sourceRef:
        kind: GitRepository
        name: flux-system
        namespace: flux-system
    targetNamespace: <app-name>
```

3. **Create HelmRepository** (if chart is not in Flux's built-in repositories):

```yaml
# kubernetes/apps/<app-name>/<app-name>/app/helmrepository.yaml
apiVersion: source.toolkit.fluxcd.io/v1
kind: HelmRepository
metadata:
    name: <repo-name>
spec:
    interval: 1h
    url: https://charts.example.com
```

4. **Create HelmRelease**:

```yaml
# kubernetes/apps/<app-name>/<app-name>/app/helmrelease.yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
    name: <app-name>
spec:
    chart:
        spec:
            chart: <chart-name>
            sourceRef:
                kind: HelmRepository
                name: <repo-name>
            version: "<version>"
    interval: 1h
    values:
        # Chart values here
```

5. **Push to git** — Flux will automatically detect and apply the new resources.

**Pitfalls**:

- **Secrets must be sops-encrypted**: Any secrets must be stored in `.sops.yaml` files and added to the `components/sops` component.
- **Health checks**: Include health checks in the Kustomization to ensure Flux waits for the app to be ready before proceeding.
- **Remediation**: The cluster-level `ks.yaml` (`kubernetes/flux/cluster/ks.yaml`) adds default remediation strategies to all HelmReleases. Do not override unless necessary.
- **Namespace conflicts**: Ensure the namespace doesn't already exist or is managed elsewhere.
- **Chart-hardcoded fields need `spec.postRenderers`**: If a Helm chart hardcodes a
  field you must override (e.g. `truenas-csi` hardcodes the `iscsi-dir` hostPath as
  `type: Directory`, which fails on Talos because `/etc/iscsi` is created late by
  the iSCSI system container — the CSI node pod gets stuck in ContainerCreating),
  add a Kustomize strategic-merge patch to the HelmRelease. A live
  `kubectl patch` is reverted by Flux on the next reconciliation (1h); a
  `postRenderers` patch is durable:

    ```yaml
    spec:
        postRenderers:
            - kustomize:
                  patches:
                      - target:
                            kind: DaemonSet
                            name: truenas-csi-node
                        patch: |
                            apiVersion: apps/v1
                            kind: DaemonSet
                            metadata:
                              name: truenas-csi-node
                            spec:
                              template:
                                spec:
                                  volumes:
                                    - name: iscsi-dir
                                      hostPath:
                                        path: /etc/iscsi
                                        type: DirectoryOrCreate
    ```

    Verify locally before committing: `helm template` the chart, then run the
    patch through `kustomize build` and confirm the rendered field changed
    (see `kubernetes/apps/truenas-csi` for the working example).

## Use Case 4: Installing an Application from Docker Compose

When migrating from Docker Compose to Kubernetes/Helm:

1. **Identify the service components** in the compose file
2. **Find an existing Helm chart** or create a custom one
3. **Map compose environment variables** to Helm values or Kubernetes ConfigMaps/Secrets
4. **Map compose volumes** to PersistentVolumeClaims (using the appropriate StorageClass)
5. **Map compose ports** to Kubernetes Services and (if needed) HTTPRoutes
6. **Follow Use Case 3** to deploy

**Pitfalls**:

- **Network differences**: Docker Compose services communicate via a bridge network. In Kubernetes, use Services for inter-pod communication.
- **Volume persistence**: Docker volumes are host-local. In Kubernetes, use PersistentVolumeClaims with the appropriate StorageClass (`truenas-nfs` for shared, `truenas-iscsi` for single-writer).
- **DNS**: Docker Compose uses service names for DNS. In Kubernetes, use service names within the same namespace, or `service.namespace.svc.cluster.local` for cross-namespace.
- **Resource limits**: Docker Compose has no default resource limits. Always set requests and limits in Kubernetes.
- **Health checks**: Docker Compose restart policies are simple. Kubernetes health checks (liveness, readiness, startup) provide more control.

## Use Case 5: Migrating an Application from Another Kubernetes Cluster

This use case covers migrating an application from an existing cluster (e.g., k3s) to the Talos cluster. The process was refined through the Sonarr migration (PR #50, #51).

### Migration Process (k3s → Talos)

1. **Assess the source deployment**:

    ```bash
    # Identify the app's pod, namespace, and resources
    kubectl get pods -n <namespace> -o wide
    kubectl get pvc -n <namespace>
    kubectl get ingress -n <namespace> -o yaml
    ```

2. **Create the target deployment manifests** following Use Case 3 pattern:
    - Use `truenas-iscsi` StorageClass for single-writer config PVCs
    - Use `truenas-nfs` StorageClass or static NFS PV for shared/read-many data
    - Set explicit resource requests and limits
    - Set PUID=0, PGID=0 for linuxserver images
    - Set TZ=Europe/Malta
    - Do NOT pin to specific nodes (unlike k3s which may have been pinned)
    - Use the same image tag as the source for compatibility

3. **Create a migration script** for config transfer:
    - Scale down the new deployment (0 replicas)
    - Export config from old PVC via tar in a pod
    - Download tar to local machine
    - Upload tar to new PVC via import pod
    - Scale up the new deployment
    - Verify the app is working
    - Scale down the old deployment (keep for rollback)

4. **Handle race conditions in migration scripts**:
    - Export pod should create a done marker file when finished
    - Script should poll for the done marker before proceeding
    - Import pod should wait for the tar file to exist before extracting

5. **Create Gateway API HTTPRoute** (not Ingress):

    ```yaml
    apiVersion: gateway.networking.k8s.io/v1
    kind: HTTPRoute
    metadata:
        name: <app-name>
        namespace: <app-name>
    spec:
        hostnames:
            - <app-name>.garage.neo-tix.com
        parentRefs:
            - group: gateway.networking.k8s.io
              kind: Gateway
              name: envoy-external
              namespace: network
        rules:
            - backendRefs:
                  - group: ""
                    kind: Service
                    name: <app-name>
                    namespace: <app-name>
                    port: 80
                    weight: 1
              matches:
                  - path:
                        type: PathPrefix
                        value: /
    ```

6. **Push to git** — Flux will deploy everything automatically

7. **Verify**:
    - Check pod is running on Talos
    - Check HTTPRoute is accepted by gateway
    - Test the URL in a browser
    - Verify data migrated correctly

8. **Verify all services are present**:
    - Compare services on source and target: `kubectl get svc -n <namespace>` on both clusters
    - If the source had a LoadBalancer service (for direct peer connections, port forwarding, or external access), recreate it on Talos
    - For LoadBalancer services, allocate a static IP via Cilium's `lbipam.cilium.io/ips` annotation — verify the IP is not already in use before allocating
    - Example: qBittorrent requires a LoadBalancer service for the bittorrent port (6881) in addition to the ClusterIP service for the web UI

### Key Learnings from Sonarr Migration

- **NFS server IP**: Talos cluster uses `172.20.17.150` for TrueNAS NFS (not `172.20.0.10` used by k3s). Verify port 2049 is open.
- **Media data**: If media is on TrueNAS NFS, no data migration needed — just point the new PVC/PV to the same NFS export.
- **Config data**: Must be migrated via tar export/import. Use `truenas-iscsi` PVC for config.
- **Domain change**: k3s used `cloud.neo-tix.com`, Talos uses `garage.neo-tix.com`.
- **Ingress → HTTPRoute**: k3s used Ingress resources, Talos uses Gateway API HTTPRoute.
- **Node pinning**: k3s deployments were pinned to specific nodes (e.g., `coreos-vm3`). Talos deployments should not be pinned.
- **Flux reconciliation**: If Flux doesn't pick up changes, force reconcile:
    ```bash
    kubectl annotate kustomization <name> -n <namespace> reconcile.fluxcd.io/requestedat="$(date +%s)" --overwrite
    ```
- **Rollback**: Keep the old deployment scaled down (not deleted) until the new one is verified working.

### Key Learnings from Jackett Migration

- **Strict image tags for dependabot**: Use specific version tags (e.g., `linuxserver/jackett:amd64-0.24.2663`) instead of `latest` or `amd64-latest`. This allows dependabot/renovate to track and propose upgrades. Check Docker Hub or the upstream GitHub releases for the latest stable version.
- **Storage class mapping**: k3s used `truenas-nfs-dynamic` for dynamic PVCs. On Talos, use `truenas-iscsi` for single-writer config PVCs (better performance) or `truenas-nfs` for shared/read-many data.
- **Authelia not used on Talos**: Do not add auth annotations (e.g., `http-auth` or similar) to HTTPRoute or Ingress resources. Authentication is handled differently on the Talos cluster.
- **No node pinning**: Talos deployments should not use `nodeSelector` to pin to specific nodes. Let the scheduler place pods optimally.

### Key Learnings from Radarr Migration

- **Size iSCSI config PVCs generously**: The Radarr config directory was 1.6GB after compression (including media covers and database). A 1Gi PVC was too small; 2Gi was needed. Always estimate the source config size before creating the target PVC. Check with `du -sh` on the source PVC contents.
- **The 2Gi config PVC filled up over time** (2026-11-16): the `MediaCover` art cache grew to ~1.7G and pushed the volume to 100%, causing Radarr's SQLite `database or disk is full` errors (`radarr.db` / `radarr.db-wal` / `logs.db` all live on the config volume). Expanded `radarr-config` from 2Gi to 10Gi. The `truenas-iscsi` StorageClass has `allowVolumeExpansion: true`, so the fix is editing `pvc-config.yaml` only — the media `pv-media`/`pvc-media` (NFS, 4Ti) are untouched. **Pitfall: a PVC `storage` request can only grow**, so the live PVC and the repo file must agree, otherwise Flux (which reconciles from `main`) tries to patch the PVC back down and the Kustomization fails. After patching the live PVC, restart the pod once — the TrueNAS CSI node plugin runs `NodeExpandVolume` (ext4 online resize) on pod (re-)start; until then the PVC stays in `FileSystemResizePending`.
- **Verify tar integrity after transfer**: Large tarballs transferred via `kubectl cp` can be corrupted. Verify with `tar -tzf` on both source and destination before attempting extraction.
- **Config import can fail silently**: The import pod may fail due to "No space left on device" without obvious error messages. Check pod logs and PVC capacity.
- **Squash merge awareness**: When a PR is squash-merged, subsequent PRs based on the original branch will have merge conflicts. Always check if the previous PR was squash-merged before pushing follow-up changes. If so, create a new branch from `main` for a new PR.

### Key Learnings from LiteLLM Migration

- **Stateless proxies keep their DB external**: litellm stores all state (API keys, models, spend logs — a 4 GB database) in Postgres. Per the no-in-cluster-databases rule, the database stays on k3s and is exposed to the LAN via a LoadBalancer service created there (`postgres16-external` in the `postgresql16` namespace, MetalLB-assigned `172.20.0.138:5432`). This creates a **cross-cluster dependency**: the k3s `postgresql16` namespace must not be deleted until the database is migrated separately.
- **Verify cross-cluster DB reachability from a pod on the new cluster**, not from the workstation — the workstation and the cluster may be on different networks. Run a probe pod on the new cluster using the app's own image (it already has the DB driver), authenticated as the app user, and confirm a real query succeeds.
- **Reuse existing keys when a dependent service already holds them**: litellm's master key was already in open-webui's sops secret (open-webui points at litellm), so the key was reused without rotation — no client-side changes needed.
- **k3s ingress IP allowlists do not carry over**: the k3s ingress used a `whitelist-source-range` annotation; there is no equivalent mechanism for HTTPRoutes in this repo. Note the difference in the PR.
- **Add probes to proxy workloads**: the k3s source had none. The Talos manifests add a startup probe with a 10-minute budget (litellm's first boot runs the DB schema sync and is slow), plus liveness and readiness.

### Key Learnings from Headscale Migration

- **Host-endpoint apps migrate as exposure, not workload**: headscale runs as a host process on `172.20.17.17` (not in a container). The k3s side was selectorless ClusterIP Services + manual `Endpoints` objects + an Nginx Ingress. On Talos this maps directly to the hermes-dashboard / k8s-api pattern: `Service` (no selector) + `Endpoints` + `HTTPRoute`. No PVC or config migration is involved — only the cluster-side exposure moves.
- **headplane (the headscale web UI) serves under `/admin/`**: headplane on port 3000 returns 404 at `/` and serves the login page under `/admin/`. The HTTPRoute must keep the `/admin/` → `headplane:3000` rule ahead of the `/` → `headscale:8085` rule (Gateway API evaluates rules in order).
- **Verify host endpoints from a pod on the new cluster before merging**: a curl probe pod on Talos confirmed `172.20.17.17:8085/health` → `{"status":"pass"}` and `172.20.17.17:3000/admin/` → 302 → `/admin/login` — the same checks a merge+Flux deploy will rely on.
- **Gateway API handles WebSocket upgrades natively**: the k3s Ingress needed a `configuration-snippet` for `Upgrade`/`Connection` headers; the Talos HTTPRoute needs no equivalent annotation.

### Key Learnings from Authelia Migration

- **Authelia's state is three components, not just a PVC.** The k3s
  DaemonSet ran with a ConfigMap (`configuration.yaml`), a Secret
  (three keys referenced via `AUTHELIA_*_SECRET_FILE` env vars), and a
  PVC holding the local storage database (`db.sqlite3`), the users
  file (`users_database.yml`) and `notification.txt`. A migration that
  only carries the PVC leaves the pod crash-looping on fatal config
  errors (`authentication_backend not configured`, `storage not
  configured`, `notifier not configured`).
- **`STORAGE_ENCRYPTION_KEY` is bound to the database file — carry it
  over unchanged.** Authelia's local storage encrypts `db.sqlite3` at
  rest with this key; rotating it orphans the migrated database
  (it can no longer be decrypted). `JWT_TOKEN` and
  `SESSION_ENCRYPTION_KEY` are safe to regenerate — only active
  sessions/JWTs are invalidated, users just re-login on cutover.
- **Authelia's health endpoint is `/api/health`, not `/health`.**
  Probes on `/health` 404 forever; the pod never becomes ready even
  when the app is healthy.
- **Domain re-pointing in `configuration.yaml`**: `session.domain`,
  `totp.issuer` and the `access_control` `domain_regex` entries all
  carry the old base domain (`cloud.neo-tix.com` → `garage.neo-tix.com`).
  `default_redirection_url` pointed at `www.cloud.neo-tix.com`, which is
  not hosted on Talos — it now lands on `auth.garage.neo-tix.com`.

### Key Learnings from the File Browser Fix

- **The new `filebrowser/filebrowser` image (v2.63.x) hardcodes its paths**: the
  `/init.sh` entrypoint injects `--config=/config/settings.json` when no `-c`
  argument is given, and the baked-in config points at
  `database: /database/filebrowser.db`. `workingDir` is ignored entirely — a
  `workingDir: /db` fix that worked on the old `filebrowser/file-browser`
  image silently stopped working after a Renovate image bump, and filebrowser
  re-initialized a fresh ephemeral DB with a random admin password on every
  restart (crash loop). To customize, mount a ConfigMap at `/config` with your
  own `settings.json` — `init.sh` only copies `/defaults/settings.json` when
  `/config/settings.json` is absent.
- **The database file must be named `filebrowser.db`**: the k3s deployment ran
  with an explicit `-d /db/database.db`, so the PVC held `database.db`. The
  new image would never find it even after remounting. Renamed it to
  `filebrowser.db` in the PVC (one-shot probe pod, deployment scaled to 0 —
  the PVC is RWO).
- **Tar migrations can drop file ownership**: the k3s→Talos transfer left
  `filebrowser.db` as `root:root 600`, while the image runs as uid 1000 →
  `open /database/filebrowser.db: permission denied`. A one-shot
  `chown -R 1000:1000` in a probe pod fixed it. When migrating state, check
  ownership in the PVC, not just contents.
- **Check the listening port across image bumps**: the new image listens on
  80 (the old k3s config used 8080). containerPort, probes, and the Service
  `targetPort` all had to move to 80.

### Key Learnings from the llama-cpp (GPU Inference) Deployment

- **GPU workloads on this cluster use the GPU Operator's device-plugin
  path**: `nvidia.com/gpu` in `resources` (time-sliced, exposed by the
  operator's device plugin on `cluster-4`) plus `runtimeClassName: nvidia`
  (the RuntimeClass is created by the operator). The DRA `DeviceClass
  gpu` exists but is not the active path — the driver is not publishing
  `ResourceSlice`s, so no `resourceClaims` are used. See
  `kubernetes/apps/gpu-operator/README.md` and
  `kubernetes/apps/gpu-deviceclass/README.md`.
- **Envoy response compression breaks llama.cpp's web UI:** the global
  `BackendTrafficPolicy/envoy` (in `network`) sets Zstd/Brotli/Gzip
  compressors on every route; Envoy's compression filter strips the
  client's `Accept-Encoding` from upstream requests, and llama-server
  (full-cuda image) requires `Accept-Encoding: gzip` to serve its
  built-in web UI — web UI assets then respond
  `415 "Error: gzip is not supported by this browser"` while `/health`
  and `/models` keep working (they don't check). A route-scoped
  `BackendTrafficPolicy` fully replaces the global one, so it must
  repeat the global retry/keepalive/timeout settings (disabled
  `requestTimeout` is required for long generations) and omit the
  `compressor` field — see
  `kubernetes/apps/llama-cpp/README.md`.
- **Flux SSA drops nil fields in its two-way patch:** a server-defaulted
  field (e.g. `spec.strategy.rollingUpdate` on a Deployment created
  under the default `RollingUpdate` strategy) cannot be removed from an
  _existing_ object by setting it to `null` in the manifest — Flux's
  two-way strategic-merge patch computation skips nil values, so the
  defaulted value survives the dry-run merge and validation fails
  (`rollingUpdate: Forbidden` with strategy `Recreate`). A plain
  `kubectl apply --server-side --dry-run` of the same manifest passes;
  only Flux's diff-based patch fails. Remove the field from the live
  object once (`kubectl patch --type merge` with
  `{"spec":{"strategy":{"rollingUpdate":null}}}`); with a clean live
  object, Flux's dry-run passes.
- **A crash-looping `envoy-gateway` controller makes new HTTPRoutes look
  broken even when the manifests are correct.** The controller stops
  writing route status and new routes are never attached to a listener,
  while the data plane keeps serving the routes it already has. Symptom:
  `kubectl -n <ns> get httproute -o yaml` shows **no `status` field at
  all**. Check `kubectl -n network get pods` — if `envoy-gateway` is in
  `CrashLoopBackOff` (here: a stale pod whose network namespace could no
  longer reach the API server —
  `Get "https://<svc-ip>:443/api": dial tcp ... i/o timeout`), delete the
  pod; the replacement reconciles every route within seconds.
- **Live-tuned values must be encoded in the manifest.** A live
  `kubectl patch` of the Deployment (the 8Gi request / 22Gi limit memory
  tuning for the ~27B GGUF + 256k KV cache) is reverted by Flux on the
  next reconciliation; the working values now live in
  `deployment.yaml`.
- **Branch testing sources must not leak into production manifests:** the
  Kustomization was pointed at a test `GitRepository/llama-cpp` applied
  directly to the cluster (no manifest in this repo). Production
  manifests must use the standard `flux-system` source; the test
  GitRepository is deleted after the PR merges.
- **HF model downloads persist in the NFS cache PVC:** llama-server
  downloads GGUF repos into `/root/.cache/huggingface` (the 4Ti RWX NFS
  PVC) on first boot; models survive pod restarts. Keep PVC headroom in
  mind before adding large models, and give the startup probe a
  10-minute budget for the first NFS load.

### Key Learnings from the n8n-sandbox-service Installation

- **Privileged isolation is mandatory on Talos:** the in-cluster runner
  needs Sysbox on most clusters, but Talos has an immutable rootfs so
  Sysbox cannot be installed. Use `runner.isolation: privileged` +
  `acknowledgePrivileged: true` plus the namespace PSA label
  `pod-security.kubernetes.io/enforce: privileged`.
- **`br_netfilter` is unobtainable on Talos:** not in the kernel image
  (verified: 326 `.ko` files, zero bridge/netfilter), in no Sidero
  system extension (all 90 official v1.14.1 extensions checked), and
  the Talos factory has no kernel-module selection. The chart's
  documented escape hatch is `runner.extraEnv` with
  `SANDBOX_RUNNER_DOCKER_ACK_BR_NETFILTER_IS_LOADED=true`; the
  compensating controls are Cilium plus the chart's NetworkPolicy.
- **The four gRPC mTLS certificates need a `ca`-type Issuer with a
  pre-created keypair secret.** cert-manager's `ca` issuer only
  _verifies_ an existing secret — it does not generate one
  (`pkg/issuer/ca/setup.go` → `ErrGetKeyPair`). A `selfSigned` issuer
  is wrong for this chart: it self-signs each certificate individually
  (no shared CA), so mutual TLS verification between API and runner
  fails with `x509: certificate signed by unknown authority`. The CA
  keypair (`n8n-sandbox-ca-tls`, 10-year, `CA:TRUE`) is stored
  sops-encrypted in git.
- **Flux OCI HelmRepositories require `type: oci`:** with the default
  type the `oci://` URL scheme is rejected (`invalid Helm repository
  URL`), and the HelmRelease stalls at `SourceNotReady`. Flux also
  appends the chart name to the OCI URL — do not include it in the URL.
- **RWO PVC rolling updates stall:** a Deployment with an RWO PVC can
  get stuck when the new pod (surged) cannot mount the PVC while the
  old pod still holds it; the 5-minute Helm upgrade times out and the
  HelmRelease stalls (`MissingRollbackTarget`). Break the deadlock by
  deleting the old pod; the PVC data persists.
- **A stalled HelmRelease does not self-recover:** once
  `Stalled/MissingRollbackTarget` is set, reconciles keep failing.
  Delete the HelmRelease (remove its finalizer with
  `--type merge` `finalizers: null` if the delete hangs) and let Flux
  recreate it for a clean install.
- **TLS secrets are loaded at process start:** after the mTLS
  certificates are re-issued, restart the API and runner pods — the
  running processes keep the old keys/certs in memory and mTLS keeps
  failing until they reload the new secrets.

### Key Learnings from the n8n 3.4 Upgrade Crashloop

- **n8n 3.4.x has a slow startup and needs a `startupProbe`.** n8n 3.4.x
  takes ~65s to serve `/healthz` (it builds the workflow dependency index,
  runs cluster checks, and migrates durable poll triggers on boot). With
  only a liveness probe (`failureThreshold: 3` × `periodSeconds: 10` = 30s
  budget), the kubelet SIGTERMs the container mid-boot and the pod
  CrashLoopBackOffs — exactly what happened after the 3.3.0 → 3.4.1 image
  bump. Add a `startupProbe` with a generous budget (`failureThreshold: 30`
  × `periodSeconds: 10` = 300s); while the startup probe runs, the
  liveness/readiness probes are paused, and it hands off to the liveness
  probe once n8n is serving. Same pattern as the 10-minute startup-probe
  budget used for litellm.
- **Diagnose a slow start with a probe-less debug pod.** Create a one-shot
  pod (no probes, `restartPolicy: Never`) mounting the same PVC on the same
  node and observe startup time + the health endpoint. This isolates "the
  app is slow to start" from "the app is crashing" — the n8n debug pod
  started cleanly in <65s and served `/healthz` 200, proving the crashloop
  was the probe budget, not the app.
- **`WEBHOOK_URL` is deprecated in n8n 3.4.x:** the container log points to
  `N8N_WEBHOOK_URL` instead. The repo manifest sets the legacy `WEBHOOK_URL`
  env var; it still works in 3.4.1 but is slated for removal. If webhooks
  misbehave after a future n8n upgrade, migrate the env var to
  `N8N_WEBHOOK_URL`.

### Key Learnings from the 2026-12-13 iSCSI read-only volume incident (cluster-wide)

- **Root cause: an iSCSI network flap left two LUNs read-only — not an app
  bug.** Between 17:42 and 17:57 UTC on 2026-12-13 the iSCSI connections
  from cluster-0 to the TrueNAS portal (`172.20.17.17:3260`) dropped
  (`detected conn error (1020/1022)`); after `session recovery timed out
  after 120 secs`, write I/O errors aborted the ext4 journals of both
  attached LUNs (`sde` = n8n, `sdb` = lidarr) and ext4 remounted them
  read-only (`emergency_ro` flag in `/proc/mounts`). **ext4 never auto-recovers
  from `emergency_ro`** — the filesystem stays RO until it is remounted, so
  the pods keep failing hours after the network recovers.
- **The n8n 3.6.1 bump was a red herring.** n8n 3.6 added a crash journal
  that writes `~/.n8n/crash.journal` at startup; on the RO volume the first
  write failed with `EROFS: read-only file system` and the pod crashlooped.
  The 3.5.3 → 3.6.1 image bump merged Dec 10, the volume went RO Dec 13 —
  the crashloop only started when the storage broke. lidarr (`sdb`) hit the
  same incident (`attempt to write a readonly database`) while its pod kept
  reporting `Running` — **a Running pod is not proof the volume is writable**.
- **Diagnosis:** from any pod mounting the PVC, `grep <mountPath> /proc/mounts`
  — the `emergency_ro` flag is definitive. The node kernel log
  (`talosctl logs kernel --nodes <ip>`) shows the full chain: `conn error` →
  `session recovery timed out` → `EXT4-fs error ... Aborting journal` →
  `Remounting filesystem read-only`.
- **Recovery without data loss:** (1) back up the app's DB files with a debug
  pod — reads still work on an RO volume (`kubectl cp`). (2) Suspend the
  workload's owner first so Flux cannot restore `replicas: 1` mid-window:
  `flux suspend kustomization <ks> -n <ns>` (ks name = app name, except
  `matrix` and `prometheus`); for HelmRelease-owned Deployments suspend the
  HelmRelease instead (`flux suspend helmrelease <hr> -n <ns>`). Then
  `kubectl scale deploy <app> --replicas=0` and wait until the
  VolumeAttachment is deleted (CSI detach; if an attachment stays stale, see
  `kubernetes/apps/observability/README.md`). (3) Scale back up: the eight
  Kustomization-managed Deployments carry `replicas: 1` in git, so
  `kubectl scale --replicas=1` matches git and survives
  `flux resume kustomization <ks> -n <ns>` — no manifest edit needed.
  prometheus-server is the exception: its Deployment is owned by the
  `prometheus` HelmRelease, so resume that (`flux resume helmrelease
  prometheus -n observability`) after scaling up. Before closing, confirm
  `kubectl -n <ns> get deploy <app> -o jsonpath='{.spec.replicas}'` is `1`,
  the pod is 1/1, and the mount shows `rw`. A fresh attach remounts ext4 rw
  with journal replay, and SQLite recovers its WAL on open. Verified: all 11
  n8n workflows intact (`n8n export:workflow --all`), lidarr error-free,
  external `https://n8n.garage.neo-tix.com/healthz` → `{"status":"ok"}`.
- **Pitfalls:** a debug pod that forgets the `volumeMount` tests the
  container overlay, not the volume (it will report WRITABLE and mislead
  you). An init container doing `mkdir -p && chown` also succeeds on an RO
  volume when the directory exists with correct ownership — its success
  proves nothing about writability. If the journal replay fails on remount
  (mount error or RO again), the next step is `e2fsck` on the detached LUN,
  with the DB backup from step (1) as the restore path.
- **If iSCSI LUNs go RO after a flap**, check the storage host's network and
  uptime (the portal host also runs headscale here); a recurring flap means
  the network path, not the filesystem, is the problem to fix.
- **The sweep found 9 affected volumes, not 2**: n8n + lidarr (recovered
  first) plus radarr, readarr, home-assistant, mautrix-whatsapp,
  minecraft-bedrock, prometheus-server and headroom across cluster-2..5. All
  recovered with the same backup → scale-0 → detach → scale-1 procedure; the
  other 26 iSCSI mounts stayed rw (their journals never aborted because the
  apps were idle during the flap). **A Running pod with a RO volume fails
  silently** — check mounts, not just pod status.
- **Sweep technique**: one hostPID+privileged debug pod per node,
  `grep kubernetes.io~csi /proc/1/mounts`, filter fstype `ext4` (the NFS
  volumes show as `nfs4`), flag `ro`/`emergency_ro` in the options field.
  Pod bind mounts share the superblock state, so the host-level view is
  equivalent to what each app sees.
- **prometheus-server needed one extra pod deletion**: after the remount its
  replacement pod kept hitting `no route to host` to the API VIP
  (172.20.64.1) — a one-off broken CNI endpoint (netshoot on the same node
  reached the VIP fine). Deleting the pod once gave a clean endpoint. Rule:
  if a post-recovery pod can't reach cluster services while other pods on the
  same node can, delete the pod before digging into CNI.
- **readarr had a second, pre-existing bug the RO mount masked**:
  faustvii/readarr 0.10 ignores PUID/PGID and runs as `nobody`, which cannot
  write the root-owned config volume — `attempt to write a readonly database`
  since the October bump (its DB hadn't been written since Oct 8). Same error
  text as an RO volume, different cause. Fix: pin `runAsUser: 0` in the
  deployment (the entrypoint does not drop privileges). Verify with `id` in
  the pod and DB mtime/WAL activity — mount flags alone are not enough.
- **headroom sits in the operator's LLM inference path**: recover it with a
  self-contained background script (scale → detach → scale → verify in one
  host-side job) so the recovery completes even if the operator's own LLM
  calls fail while headroom is down.

### Key Learnings from the Firecrawl Installation

- **Firecrawl is a multi-process stack, not one container.** The Docker
  Compose path runs one `api` container that spawns workers; the Kubernetes
  path (followed here) splits it into separate deployments all running the
  same `ghcr.io/firecrawl/firecrawl` image with different entrypoints:
  `api` (port 3002), `worker` (3005), `nuq-worker` (3006), plus
  `playwright-service` (3000), `nuq-postgres` (5432), and `redis` (6379).
  **No RabbitMQ** on the K8s path — the job queue runs on Postgres via
  `NUQ_DATABASE_URL`. See `kubernetes/apps/firecrawl/README.md`.
- **`nuq-postgres` is a job queue, not a user database.** It stores
  in-flight scrape/crawl job state and is run on an ephemeral `emptyDir`
  (matching the upstream cluster-install example). This is a deliberate,
  documented **exception** to the no-in-cluster-databases rule: it is
  transient state like the in-cluster Redis, and a pod restart drops
  in-flight jobs but no user data. If Firecrawl ever gains a persistent
  user-data DB (Supabase-backed auth), move it off-cluster.
- **Upstream only version-tags the API image.** `ghcr.io/firecrawl/firecrawl`
  has a real version tag (`2.11.162`), but `playwright-service` and
  `nuq-postgres` publish only `latest` / `linux-amd64` / sha tags (no
  version tags). Pin the API to the version tag; the other two stay on
  `latest` (Renovate tracks them by digest), matching the upstream example.
- **The firecrawl node image runs as root** (no `USER` directive in the image
  config), so `api` / `worker` / `nuq-worker` pods do **not** set the
  restricted `securityContext` (`runAsNonRoot` would break startup). The
  `nuq-postgres` (postgres:999), `redis` (redis:997), and
  `playwright-service` (uid 1000) pods do set it. The cluster PSA is in
  WARN mode, so the root node pods are admitted with warnings.
- **Self-hosted Firecrawl has no API-key auth** (`USE_DB_AUTHENTICATION=false`
  — Supabase-backed auth is unavailable self-hosted). Public traffic is
  gated by Authelia 2FA via the catch-all rule; Firecrawl is **not** in the
  bypass whitelist (no app-level login). LAN/headscale sources bypass as usual.
- **`/search` uses Google by default.** Pointing it at the in-cluster SearXNG
  requires setting `SEARXNG_ENDPOINT` **and** enabling SearXNG's JSON format
  (the searxng app currently runs with the default config, JSON off). Not
  wired up in this PR.
- **LLM features are off** by default (`OPENAI_API_KEY` unset), so `/extract`
  and LLM-backed formats are unavailable until the key is added to the secret.
- **Right-size the requests.** The upstream example's requests (api 4Gi,
  workers 3Gi, nuq-worker 5×3Gi ≈ 15.6 Gi) leave pods `Pending` on a home
  cluster — the worker nodes' allocatable is already filled by other apps'
  memory _requests_ (not actual usage). Right-size everything down (total
  ≈ 5.3 Gi, ≈ 2.2 CPU, nuq-worker 1 replica) so the stack schedules.
- **Postgres `emptyDir` + non-root needs a chown initContainer.** Running
  `nuq-postgres` as UID 999 on a root-owned `emptyDir` fails `initdb` with
  "could not change permissions ... Operation not permitted". `fsGroup: 999`
  is not enough (it sets the group, but `chmod` needs UID ownership). Add a
  root `initContainer` that `chown`s the data dir to `999:999`, and drop
  `runAsNonRoot` from the pod securityContext (it would reject the root
  initContainer); the main container still runs as 999 via `runAsUser`.

### Migration Script Template

See `kubernetes/apps/sonarr/migrate-config.sh` for a working example. Key patterns:

```bash
# Scale down new deployment
kubectl --context <new> scale deployment/<app> -n <ns> --replicas=0

# Export from old cluster
kubectl --context <old> run <app>-config-export -n <ns> --rm -i \
  --image=alpine:3.20 --restart=Never -- \
  sh -c "cd /config && tar czf /export/sonarr-config.tar.gz . && touch /export/done" \
  --volume=pvc:<app>-config:/config:ro --volume=tmp:/export

# Wait for export to complete
kubectl --context <old> wait --for=jsonpath='{.metadata.name}' --timeout=300s pod/<app>-config-export -n <ns>

# Download tar
kubectl --context <old> cp <ns>/<app>-config-export:/export/sonarr-config.tar.gz /tmp/sonarr-config.tar.gz

# Upload to new cluster
kubectl --context <new> cp /tmp/sonarr-config.tar.gz <ns>/<app>-config-import:/config/sonarr-config.tar.gz

# Import on new cluster
kubectl --context <new> exec <app>-config-import -n <ns> -- \
  sh -c "cd /config && tar xzf sonarr-config.tar.gz && rm sonarr-config.tar.gz"

# Scale up new deployment
kubectl --context <new> scale deployment/<app> -n <ns> --replicas=1
```

### Post-Migration Documentation

After each migration, update this document with:

- New learnings or pitfalls discovered
- Any deviations from the standard process
- Updated storage class or network configurations
- New domain patterns or ingress changes

This ensures future migrations benefit from the experience gained.

### Key Learnings from the Redis Migration

The Redis cluster (bitnami chart: 1 master + 2 replicas, AOF-only) ran in the
k3s `redis` namespace. It was migrated to a **standalone Docker Redis on
fileserver** (`redis.intranet.neo-tix.com`, host `172.20.17.17` /
`172.20.17.150`, port 6379) in 2026-11. The k3s `redis` namespace was
deleted afterwards.

**Migration method — live replication, no file transfer:**

1. On the target (empty) server: `CONFIG SET masterauth <password>` and
   `REPLICAOF <k3s-master-LB-IP> 6379` — a full sync copies all data live.
2. Verify `DBSIZE`/keyspace matches the source, then `REPLICAOF NO ONE`
   (two words) to promote in place — no restart needed.
3. Enable persistence on the target **before** the sync so replicated writes
   are logged: `CONFIG SET appendonly yes`.

**Pitfalls:**

- **Check every logical DB**: immich uses db0, penpot uses db1. Verify
  `dbsize` per DB (`redis-cli -n <db>`) — the keyspace summary only shows
  non-empty DBs.
- **The cluster upstream DNS is `172.20.0.3`** (see `upstreamDNS` in
  `talos/topf.yaml`), not `172.20.0.10`. New intranet records must exist on
  `172.20.0.3` or pods get `SERVFAIL` via CoreDNS even though direct
  `dig @172.20.0.10` works. CoreDNS `serve_stale` can keep serving stale
  negative answers for a while after a record is added.
- **Runtime `CONFIG SET` is not persisted**: `appendonly yes` and
  `masterauth` set at runtime are lost on restart. The standalone Docker
  Redis must carry `appendonly yes` in its own config file / compose
  environment to survive restarts.
- **Dormant consumers still need updating**: penpot (k3s, 0/0) and honcho
  (k3s, disabled) still referenced the old in-cluster service; a cluster-wide
  scan for `redis-master` / the old LB IP is required before decommissioning.
  The `penpot-exporter` URI was also missing its password — fixed during the
  migration.
- A backup of the old AOF data was kept as a tarball on the workstation
  before the k3s `redis` namespace (and its NFS PVC) was deleted.

**Current consumers of `redis.intranet.neo-tix.com:6379`:**

- `immich` (Talos): `REDIS_HOSTNAME=redis.intranet.neo-tix.com` in
  `kubernetes/apps/immich/immich/app/server-deployment.yaml` (db0)
- `penpot` (k3s, dormant): `PENPOT_REDIS_URI` in the `penpot-backend` and
  `penpot-exporter` deployments (db1)
- `firecrawl` (Talos): `REDIS_URL` / `REDIS_RATE_LIMIT_URL` in the SOPS
  secret `firecrawl` (db2) — `redis://:…@redis.intranet.neo-tix.com:6379/2`

**Standing rule — one logical DB per app:** every app that uses the shared
out-of-cluster Redis gets its **own database index** (the `/N` suffix in the
connection URL, or the app's db config) so key spaces never collide. The
allocation so far: db0 = immich, db1 = penpot, db2 = firecrawl. When adding a
new Redis consumer, pick the **next free index** and record it here (and in the
app's README). Verify each index is free with `redis-cli -n <db> DBSIZE`
before assigning it — the keyspace summary only lists non-empty DBs, and a
dormant app (0/0 replicas) can still "own" an index that shows 0 keys.

### Key Learnings from the beellama LocalAI backend

The `beellama` backend (beellama.cpp, a llama.cpp fork with KVarN KV-cache
support) runs inside LocalAI as a **second backend gallery** on top of the
built-in one, plus a **credentials file** for the private gallery fetch and
the private GHCR image pull. Wired up in PR #489 (2026-11); the second-gallery

- credentials pattern is verified end-to-end on the live `local-ai` pod
  (LocalAI `v4.12.1`).

**Architecture:**

- **The backend is a separate image speaking LocalAI's gRPC backend protocol**
  (a thin shim, "Approach B"): `ghcr.io/rafelbev/localai-beellama-backend:v0.1.0`,
  built and published by the Talos GitHub runners from the private repo
  `rafelbev/localai-beellama-backend`.
- **`LOCALAI_BACKEND_GALLERIES` extends, it does not replace:** a JSON list of
  `{"url", "name"}` entries; LocalAI **appends** it to the built-in default
  gallery, so the default stays intact.
- **`github:` URI grammar:** `github:<owner>/<repo>/<path>@<ref>` resolves to
  `https://raw.githubusercontent.com/<owner>/<repo>/<ref>/<path>` (ref
  defaults to `main`). The gallery file is `gallery.yaml` in the private repo;
  entries carry `name`, `description`, `uri`, `alias`, `tags`, `version`,
  `mirrors`, `capabilities`, `sha256`.
- **Credentials file** (`LOCALAI_CREDENTIALS_FILE`, mounted read-only from the
  `local-ai` Secret, key `CREDENTIALS_FILE`): a YAML list mapping hosts to
  **exactly one** auth kind — `basic`, `bearer`/`bearer_env`/`bearer_file`, or
  `header`. Ours uses `bearer_env` references only, so **no secret material
  lives in the file**: `github.com/rafelbev` → `GITHUB_TOKEN` (fine-grained
  PAT, `read:contents`) and `ghcr.io` → `GHCR_TOKEN` (fine-grained PAT,
  `read:packages`). One rule covers `raw.githubusercontent.com` too — the raw
  host is mapped onto `github.com/<org>`.
- **Installed backends land in `/data/backends`** (`${basepath}/backends`, the
  data directory) — NOT the `/backends` PVC; `LOCALAI_BACKENDS_PATH` is unset.
- `LOCALAI_AUTOLOAD_BACKEND_GALLERIES` defaults to `true`, so the gallery is
  fetched at container startup.

**Pitfalls:**

- **A malformed credentials file makes LocalAI exit at startup** — the parser
  is strict (`KnownFields`: unknown fields or two auth kinds fail hard), so a
  bad file crash-loops the pod. A healthy pod means the file parsed OK.
- **GHCR pulls require a fine-grained PAT, not an OAuth token:** the
  `gh auth token` OAuth token (`gho_`) is rejected by GHCR's Docker endpoint
  with `DENIED: invalid token` — proven even on a **public** image
  (`ghcr.io/fluxcd/flux2:v2.4.0`), so it is a token-**type** rejection, not a
  repo-permission one. A fine-grained PAT with `read:packages` (+
  `read:contents`) on the target repo is required (confirmed by cli/cli#5174).
  The `local-ai` Secret `GHCR_TOKEN` still carries the OAuth token, so backend
  _install_ from GHCR is blocked (`installed: false` in the catalog) until it
  is rotated.
- **Install endpoint is `POST /api/backends/install/<id>`** (path param,
  discovered from the UI JS bundle) — a JSON body 404s. There is **no**
  `local-ai backends` CLI subcommand in v4.12.1; use the web UI (Explore →
  backends → Install) or the API.
- **`GET /api/backends` (with `X-API-Key`) is the authoritative runtime
  evidence:** the pod log buffer is small and the startup lines (gallery /
  credentials loading) scroll out quickly. The catalog lists
  `beellama@beellama` with `installed: false` → `true` after install.
- **The API key is the `API_KEY` Secret key, not `LOCALAI_API_KEY`:** the
  `local-ai` Secret carries both; `LOCALAI_API_KEY` is empty and `API_KEY`
  (64 chars) is what authorizes the API. Its value ends in a **trailing
  newline** — the Bearer token must include it verbatim (do not `tr -d
  '\r\n'`).
- **Rollback is trivial:** the deployment change is env additions only —
  reverting the PR leaves the built-in gallery and existing behavior
  untouched.
- Docs live in `kubernetes/apps/local-ai/README.md` ("Backend gallery
  (beellama)" section).

### Key Learnings from the Zendrite v4 Upgrade (PR #756)

- **Zendrite v4.0.0's only breaking change does not affect this repo.**
  v4 requires MSC3861 delegated-auth tokens to carry the Matrix client API
  scope (`urn:matrix:client:api:*`, upstream pat-s/zendrite#800). The
  breaking behavior only triggers for deployments with an `msc3861`
  (delegated auth / MAS) section in `zendrite.yaml` whose IdP issues no
  Matrix scopes. The `matrix` app has **no** `msc3861` section — it uses
  classic password auth (recaptcha-gated, `registration_disabled: true`),
  so the upgrade is config-neutral. If delegated auth is ever added, the
  provider must issue the client API scope or the config needs
  `msc3861.allow_tokens_without_api_scope: true`.
- **How the check is done** (reuse for future major bumps): decrypt the
  `matrix.sops.yaml` secret (`sops -d`, age key in the main worktree) and
  grep the `zendrite.yaml` payload for `msc3861|oidc|oauth|scopes`, and
  diff the repo copy against the live `zendrite-config` secret to make sure
  the repo reflects production before judging the blast radius.

### Key Learnings from the phpIPAM Migration

phpIPAM (k3s `phpipam` namespace, helm release `phpipam-1663512671`, chart
`phpipam-1.0.1`) was migrated to **TrueNAS docker-compose** in 2026-11, as two
independent stacks (PR #665): a **reusable MySQL stack** (`migration/mysql/`)
and the **phpIPAM app stack** (`migration/phpipam/`) — the same split as the
postgres stack in database-consolidation. The app stack refers to the DB by
**external host:port** (`DB_HOST`), like consolidation apps use `K3S_HOST`.

**Why a fresh install (no data carried over):** the k3s phpIPAM was already
broken. Its external DB (`mysql.intranet.neo-tix.com`) is **split-DNS and
dead** — k3s DNS maps the name to a down host, workstation DNS to a firewalled
host — and the k3s web container was stuck on its install page
(`getaddrinfo failed: Name does not resolve`). No data was recoverable, so the
TrueNAS stack starts empty and you complete phpIPAM's one-time install wizard
in a browser after deploying.

**Pitfalls:**

- **`mariadb:10.11` `healthcheck.sh` parse bug:** `--connect 2` fails with
  `Unknown healthcheck option 2` even on a healthy DB, because in this version
  `--connect` / `--innodb_initialized` are **value-less test flags**. Write
  `["CMD", "healthcheck.sh", "--connect", "--innodb_initialized"]` (no value),
  and add `start_period` so first-boot InnoDB initialization isn't counted
  against `retries`. Verified: the container reaches `healthy`.
- **Deploy the MySQL stack before phpIPAM.** The app stack has no `depends_on`
  for the (external) DB, so if the DB isn't up when phpIPAM starts, the web UI
  serves the install page / errors until it's reachable.
- **`DB_PASSWORD` must be stable after first install** — the install wizard
  records the DB credentials into the database; changing `.env` afterwards
  breaks the connection.
- **`DB_HOST` is an external address by design** (how the stack stays
  independent and the DB stays reusable). Don't "fix" it to a compose service
  name — there is no DB in the app stack.
- **The data dir is a bind mount, not a docker volume** (per preference):
  `/mnt/.ix-apps/app_mounts/dockge/stacks/mysql/mysql-data` on TrueNAS.
- **`phpipam-cron` is the background scanner**, not a required component: it
  runs `discoveryCheck.php` / `pingCheck.php` / `resolveIPaddresses.php` on
  `SCAN_INTERVAL` to keep IP status, discovered addresses, and DNS fresh. The
  web UI works without it (you'd just trigger scans manually).

## Use Case 6: Self-Hosted GitHub Runners (ARC Scale Sets)

Self-hosted GitHub Actions runners for all repos are deployed via the
`gha-runner-scale-set` model of the Actions Runner Controller (ARC), managed
entirely through Flux + SOPS in `kubernetes/apps/github-runners/`.

### Architecture

- **One controller** (`gha-runner-scale-set-controller` HelmRelease) in the
  `github-runners` namespace. It watches `AutoscalingRunnerSet` CRs in all
  namespaces and also creates/manages one **listener** Deployment per scale
  set.
- One `AutoscalingRunnerSet` per repo, each created by a
  `gha-runner-scale-set` HelmRelease (`kubernetes/apps/github-runners/github-runners/app/scale-set-<repo>.yaml`).
  Runners are registered **per repo** (`githubConfigUrl`), but every scale set
  carries the **same label `garage-ops`** — the default runner label for all
  rafelbev repos (see "Runner default for private repos" below). A job in repo
  X only ever reaches repo X's runner set, even though the label is shared.

**No webhook and no Cloudflare Tunnel are required.** The scale-set listener
holds a persistent _outbound_ message session (WebSocket) to the GitHub
Actions backend — scaling events flow over that connection, so a NATed
homelab cluster needs no public ingress. (This differs from the legacy
`actions.summerwind.net` ARC model, which needed a webhook server reachable
from GitHub.)

### Authentication

- A single sops-encrypted Secret `gha-credentials` (key `github_token`) in
  `github-runners` feeds both the controller (`GITHUB_TOKEN` env) and every
  scale set (`githubConfigSecret`).
- The token must belong to the **repo owner**: on user-owned repos,
  collaborator accounts (even with `write`) cannot create runner registration
  tokens (`POST /repos/{owner}/{repo}/actions/runners/registration-token`
  requires admin, and user repos have no admin role for collaborators). The
  bot account `rafelbev-linus-bot` is therefore a `write` collaborator on all
  repos for PR/CI work, but runner registration uses the owner's PAT.
- **Secret rotation**: requires the age key (see Encryption Rules). Encrypt
  the new value with `sops --encrypt --in-place`, commit, push — Flux
  reconciles.

### Adding a Repo

1. Create `kubernetes/apps/github-runners/github-runners/app/scale-set-<name>.yaml`
   (copy an existing one; set `runnerScaleSetName` = repo name lowercased,
   `scaleSetLabels: [garage-ops]`, and `githubConfigUrl` =
   `https://github.com/rafelbev/<Repo>`).
2. Add the file to `github-runners/app/kustomization.yaml`.
3. Push — Flux deploys the scale set.
4. In workflows: `runs-on: garage-ops` (the shared label — see below).

### Runner default for private repos

Since 2026-12-26 **all private rafelbev repos run their CI on the
self-hosted ARC runners** instead of GitHub-hosted `ubuntu-latest`:

- Every private repo has a scale set here (label `garage-ops`), and its
  workflows use `runs-on: garage-ops`. The **petpad template** already carries
  this, so projects created from it default to self-hosted runners — they
  still need a scale set added per the "Adding a Repo" steps above.
- **Android builds need an SDK setup step**: the runner image ships no Android
  SDK (GitHub-hosted runners do). Android workflow jobs install it with
  `android-actions/setup-android` (`platforms;android-35` + build-tools for
  AGP 8.7) and cache `~/.android/sdk` between runs.
- **Docker-based workflows stay on `ubuntu-latest`**: the runner pods have no
  Docker daemon, so `docker/build-push-action` cannot run on them (e.g.
  news-briefing's docker-publish/backend-release). Keep those jobs
  GitHub-hosted until a daemon-capable runner exists.
- GitHub-hosted runners 403 on account-credential requests to ghcr.io/token
  (verified 2026-12-25), so anything needing authenticated private-GHCR
  access must run on the self-hosted runners (home egress).

### Operations

```bash
# Scale sets (one row per repo)
kubectl -n github-runners get ars

# Runners (ephemeral pods scale with pending jobs)
kubectl -n github-runners get pods -l actions.github.com/scale-set

# Controller / listener health
kubectl -n github-runners get deploy
flux get hr -n github-runners
```

### Pitfalls

- `minRunners: 0` / `maxRunners: 2` per repo — idle cost is only the
  listener pods; concurrent job capacity is bounded by cluster resources.
- `runnerScaleSetName` must be a valid K8s object name: repo names with
  uppercase letters are lowercased (e.g. `Chocolatey-Packages` →
  `chocolatey-packages`), which is also the `runs-on` label.
- The scale-set chart fails offline rendering without
  `controllerServiceAccount` set — it is set explicitly in every HR
  (`gha-runner-scale-set-controller-gha-rs-controller` in `github-runners`).
- The controller chart and scale-set chart versions are released in lockstep
  (`0.15.0`); bump both together.
- The `gha-credentials` Secret must exist in the cluster before runners can
  register — until it is present, the scale sets stay in a failed/degraded
  state and retry on each reconciliation.

## Use Case 7: Authelia Protection Evaluation for New HTTPRoutes

Every `*.garage.neo-tix.com` HTTPRoute is fronted by the `envoy-external`
gateway. Authelia (`auth.garage.neo-tix.com`) acts as a **2FA gate** for
public traffic: its `access_control` rules evaluate the client IP from
`X-Forwarded-For` (which the Envoy gateway stamps with the real public IP —
VyOS preserves the source address on its TCP forward). The rules are:

1. **`bypass`** for `internal` sources (`172.20.0.0/16` LAN, `100.64.0.0/10`
   headscale) — all hosts, LAN-side.
2. **`bypass`** for a **whitelist** of hosts that already gate themselves
   with their own username/password (or equivalent) authentication — all
   sources. Adding a host here means Authelia's 2FA does not stack on top of
   the app's own login.
3. **`two_factor`** for everything else — public sources must complete 2FA.

### Evaluation when deploying a new HTTPRoute

When you add a new `*.garage.neo-tix.com` HTTPRoute (Use Case 3, 4, or 5),
you **must** evaluate whether the backend app has its own
username/password (or equivalent) authentication:

- **Yes** (the app has its own login) → add the host to the `bypass`
  whitelist in `kubernetes/apps/authelia/authelia/app/configmap.yaml`
  (escape the dots: `'newhost\.garage\.neo-tix\.com'`).
- **No** (the app has no auth of its own) → do nothing; the host is
  automatically 2FA-protected by the catch-all `two_factor` rule.

**This evaluation must be recorded in the PR description** so reviewers can
verify the decision. Include a line such as:

> **Authelia:** `<host>.garage.neo-tix.com` has its own username/password
> auth → added to the bypass whitelist. _(or: has no app-level auth →
> stays 2FA-protected, no whitelist change needed.)_

### Current bypass whitelist (own username/password auth)

As of this writing, the following hosts are in the `bypass` whitelist:

`audiobookshelf` · `chat` (Open WebUI) · `esphome` · `file` · `git`
(Forgejo) · `gonic` · `headlamp` · `headscale` · `hermes-dashboard` ·
`home-assistant` · `jellyfin` · `llama-cpp` · `litellm` · `matrix` ·
`music` (Music Assistant) · `n8n` · `photos` (Immich) · `proxmox` ·
`qbittorrent`

### Pitfalls

- **Escaped dots in the whitelist regexes.** The whitelist entries use
  escaped dots (`photos\.garage\.neo-tix\.com`) so they match exactly and
  don't accidentally swallow subdomains or neighbouring hosts the way the
  loose catch-all `'(.*).garage\.neo-tix\.com'` does.
- **Rule order matters.** Authelia evaluates `access_control.rules` in
  order; the first match wins. The whitelist `bypass` rule must come
  **before** the `two_factor` rule, otherwise it is never reached.
- **Token / API-key auth also qualifies for the whitelist.** Apps like
  `headscale` (token), `litellm` (API key), and `llama-cpp` (API key) gate
  themselves with their own auth mechanism and are included in the bypass
  whitelist — Authelia's 2FA does not stack on top of them.
- **The `internal` network list is precise, not broad.** It is
  `172.20.0.0/16` + `100.64.0.0/10`. Do not revert it to the old broad
  private ranges (`10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/18`) — that
  would let any private-range source (including the VyOS hop) bypass auth.

## GitHub Actions CI (Workflows)

Workflows live in `.github/workflows/` and are linted by **zizmor** in two
places: locally as a lefthook pre-commit (`.lefthook.toml` → `zizmor --offline
{staged_files}`) and in CI (`.github/workflows/zizmor.yaml`), so PRs that
bypass local hooks (force-push, external contributors, bot PRs) are still
audited.

### Workflows

- **Flate** (`.github/workflows/flate.yaml`) — runs `flate test all` on PRs to
  `main`, only when `kubernetes/**` changes. GitOps sanity check.
- **Label Sync** (`.github/workflows/label-sync.yaml`) — syncs repo labels from
  `.github/labels.yaml` on push to `main` / `workflow_dispatch`.
- **Zizmor** (`.github/workflows/zizmor.yaml`) — CI security lint of all
  workflow files. Runs on PRs + push to `main`.

### Best-practice conventions

- **SHA-pin every action** (with a `# vX.Y.Z` comment); Renovate keeps them
  current via the `github-actions` manager group.
- **Least-privilege permissions**: `contents: read` by default; grant write
  only at the job level that needs it (workflow-level `permissions: {}`).
- **`actions/checkout` with `persist-credentials: false`** everywhere.
- **Concurrency** groups keyed on workflow + PR/ref with
  `cancel-in-progress: true` for re-runnable jobs.

### Pitfalls

- **Never commit secrets.** A plaintext `github-push-token.txt` was found
  tracked in git and has been removed from tracking + gitignored. Any
  token/credential file must be gitignored; cluster-bound secrets go in
  SOPS-encrypted `.sops.yaml` files only. A secret that has already been
  pushed to git history must be **rotated**, not just removed.
- The **zizmor CI** job uses `runs-on: ubuntu-latest` (the `zizmor-action`
  release in use is incompatible with `ubuntu-slim`) and sets
  `advanced-security: false` (private repo, no GitHub Advanced Security).
- **Flate treats SOPS-encrypted keys as missing** (it renders offline and
  does not decrypt), so every `${SECRET_*}` reference resolves to an empty
  value. Most apps tolerate an empty value, but a Helm chart whose template
  guards a SOPS-backed value with `required "… is mandatory"` (e.g. the
  k8s-gateway Corefile's `required "Delegated domain ('domain') is
  mandatory"` on `.Values.domain`) makes `helm template` fail and flate
  reports that HelmRelease as errored. Provide dummy values via
  `--supply ./offline-inputs.yaml` (a reference-only `cluster-secrets`
  Secret in the app's namespace with valid dummy values) — see
  `offline-inputs.yaml` at the repo root. Add a supply entry in the
  matching namespace whenever a new chart `required`-guards a SOPS value.

## Testing and Previewing Changes

Before merging a PR, preview the changes that will be applied to the cluster.

### Preview Flux Kustomization Changes

Use `flux diff kustomization` to preview local changes as they would be applied:

```bash
# Preview changes for a specific kustomization
flux diff kustomization <name> --path ./kubernetes/apps/<app>/<app>/app

# Preview with local sources (for testing branch changes)
flux diff kustomization <name> \
  --path ./kubernetes/apps/<app>/<app>/app \
  --local-sources GitRepository/flux-system/flux-system=.

# Recursive diff for all kustomizations
flux diff kustomization <name> --path ./kubernetes/apps --recursive
```

### Preview Helm Chart Changes

```bash
# Render Helm chart templates locally
helm template <release-name> <chart-path> -f values.yaml

# Compare rendered manifests with cluster state
helm template <release-name> <chart-path> -f values.yaml | kubectl diff -f -
```

### Preview Talos Configuration Changes

```bash
# Show pending Talos config changes without applying
just talos diff

# Render Talos configs to inspect
just talos render
```

### Testing Workflow for PRs

1. **Check out the PR branch**:

    ```bash
    git checkout <pr-branch>
    ```

2. **Preview the changes**:

    ```bash
    # For application changes
    flux diff kustomization <app-name> --path ./kubernetes/apps/<app>/<app>/app

    # For Talos changes
    just talos diff
    ```

3. **Review the diff output**:
    - Check for unexpected resource changes
    - Verify no resources are being deleted unintentionally
    - Confirm configuration values are correct

4. **Apply to staging** (if available) or merge with caution

### PR Review Checklist Addition

- [ ] Changes previewed with `flux diff kustomization` or `just talos diff`
- [ ] Diff output reviewed for unexpected changes
- [ ] No unintended resource deletions

### Encryption Rules

- All secrets are encrypted with SOPS using the age key defined in `.sops.yaml`
- **Never change the age key recipient** without re-encrypting ALL sops files with the new key
- SOPS files must be encrypted before committing to git

### Common Commands

```bash
# Encrypt a file
sops --encrypt --in-place file.yaml

# Decrypt a file (for inspection)
sops --decrypt file.yaml

# Edit a sops-encrypted file (opens in editor, re-encrypts on save)
sops --edit file.sops.yaml
```

**Pitfalls**:

- **Wrong age key**: If you re-encrypt files with a different age key than the one in `.sops.yaml`, decryption will fail for everyone. This happened in PR #37 — all sops files were re-encrypted with a different recipient, causing cluster-wide decryption failures.
- **Unencrypted secrets in git**: Always verify sops files are encrypted before committing. Run `sops --decrypt` on each file to verify it decrypts correctly.
- **Secret rotation**: When rotating secrets, update the sops file and push. Flux will automatically reconcile.

## Debugging Checklist

When something isn't working:

1. **Check Flux status**:

    ```bash
    flux get sources git -A
    flux get ks -A
    flux get hr -A
    ```

2. **Force Flux sync** (if needed):

    ```bash
    just kube reconcile
    ```

3. **Check pods**:

    ```bash
    kubectl -n <namespace> get pods -o wide
    ```

4. **Check pod logs**:

    ```bash
    kubectl -n <namespace> logs <pod-name> -f
    ```

5. **Describe resources**:

    ```bash
    kubectl -n <namespace> describe <resource> <name>
    ```

6. **Check namespace events**:

    ```bash
    kubectl -n <namespace> get events --sort-by='.metadata.creationTimestamp'
    ```

7. **Check Cilium status**:
    ```bash
    kubectl -n kube-system exec ds/cilium --container cilium-agent -- cilium status
    ```

## Talos-Specific Debugging

```bash
# Check node status
talosctl nodes

# Check node events
talosctl get events

# Check kubelet logs
talosctl kubelet logs

# Check system services
talosctl get services
```

### Diagnosing a stuck boot (the dependency chain)

When a node is stuck at `stage: booting` with `Kubelet: Unhealthy`, read the
**kernel boot log** — it shows the full service dependency chain and the exact
failing task:

```bash
talosctl logs kernel --nodes <ip> --tail 200
```

The boot gates everything on a chain: `writeUserFiles` / `unattended install` →
`cri` (waiting for `sandboxd` to register) → `kubelet` / `etcd` / `trustd`. If
`writeUserFiles` fails, the whole chain stalls while `apid` stays healthy
(port 5000 open). The kernel log names the failing task verbatim, e.g.
`task writeUserFiles (1/1): writeUserFiles failed ... create operation not
allowed outside of /var`.

### v1.14 resource names (for `talosctl get`)

The v1.14 API uses resource types that differ from older versions. The full list
is `talosctl get rd --nodes <ip>`. Commonly used:

| Resource                  | What it tells you                                                  |
| ------------------------- | ------------------------------------------------------------------ |
| `machinestatus`           | `stage` (booting/running), `ready`, `created`/`updated` timestamps |
| `containerinstancestatus` | Which system containers (kubelet/etcd/trustd) are actually running |
| `containerspec`           | Which containers machined is _supposed_ to create                  |
| `machineconfig`           | The exact config stored on the node (compare to rendered)          |
| `etcdmember`              | The node's etcd member ID (changes after rejoin)                   |

`containerinstancestatus` empty + `machinestatus` stuck = machined isn't
spawning system containers; read the kernel log to find why.

### Log access

```bash
# List available log sources
talosctl logs --nodes <ip>

# Read a specific service log
talosctl logs <service> --nodes <ip> --tail 100
# services: kernel, apid, machined, containerd, kubelet, etcd, trustd, ...
```

## Renovate and Dependency Management

- Renovate automatically opens PRs for dependency updates
- Renovate is configured in `.renovaterc.json5`
- This repo runs Renovate **self-hosted** via `.github/workflows/renovate.yaml`.
  Cadence is driven by a **host crontab entry** that triggers the workflow
  every 30 minutes — GitHub's `schedule` trigger is best-effort (it skipped
  ~91% of slots in practice and can be silently deactivated). The workflow's
  `concurrency` group serializes all triggers (`cancel-in-progress: true`), so
  a new tick always replaces an in-flight run. Manual `workflow_dispatch` also
  works. It replaced the hosted
  Mend.io Renovate app, which ran this repo on an uncontrolled cadence with
  2-12h discovery gaps. The bot authenticates with the `RENOVATE_BOT_TOKEN`
  repo secret (a fine-grained PAT of the `rafelbev-renovate-bot` account,
  scoped to this repo: Contents read & write, Pull requests read & write,
  and Issues read & write — the last one is required for the Renovate
  dashboard issue; fine-grained PAT permissions are immutable after
  creation, so recreate the token if a permission is missing). The hosted
  app must stay uninstalled for this repo while the workflow is active — two
  Renovate instances on one repo fight over the same branches and PRs.
- Merging a Renovate PR typically triggers Flux to apply the update

### Low-risk auto-merge

Renovate **auto-merges only low-risk updates** and leaves everything else for a
human. An update is "low risk" when **both** of these hold:

1. **Not a breaking major change** — the update type is `minor`, `patch`,
   `digest`, or `pin` (never `major`), and it is not a pre-1.0 (`0.x`) package,
   which may break at any time under SemVer.
2. **No manual intervention required** — Renovate has not flagged the update as
   breaking (`isBreaking != true`) based on the upstream changelog / release
   notes.

These are encoded in `.renovaterc.json5`:

```json5
{
  matchUpdateTypes: ["minor", "patch", "digest", "pin"],
  matchJsonata: ["isBreaking != true"],
  matchCurrentVersion: "!/^0/",
  automerge: true,
  automergeType: "pr",
},
{
  matchIsBreaking: true,
  automerge: false,
}
```

- The low-risk rule sets `automergeType: "pr"`, so a low-risk update is
  **merged as a PR once CI is green** — visible in the PR history and gated
  by the check workflows. Auto-merges cascade across runs: each merge moves
  `main`, so the remaining PRs are caught up and merged one or two per run.
  `config:recommended` / `config:base` do **not** enable `automerge`, so
  nothing auto-merges unless a rule explicitly sets it.
- `isBreaking` is decided independently of the update type from release-notes /
  changelog analysis, so a `minor` bump whose notes describe a breaking change is
  held for a human (the second `packageRule` re-asserts `automerge: false` to stay
  safe even if a future default changes).
- **Majors, `0.x` bumps, rollbacks, replacements, and breaking updates are never
  auto-merged** — they always get a PR for review. CI staying green is the
  backstop for everything that does auto-merge.

**Validating a config change** (the `renovate` CLI needs a GitHub token and a
Node v24; the validator binary is the clean path):

```bash
npx -y -p renovate@44.222.4 renovate-config-validator .renovaterc.json5 --strict
```

**Pitfalls**:

- **Major version bumps**: Major version bumps may include breaking changes. Review the PR carefully before merging.
- **Coordinated upgrades**: Some dependencies must be upgraded together (e.g., Talos and Kubernetes versions).
- **Schedule syntax**: `"every day"` is NOT a valid schedule — Renovate parses
  schedules with cron syntax (or the deprecated `@breejs/later` text syntax), and
  an unparseable string makes the **whole config invalid** (Renovate stops
  creating PRs). Use `"at any time"` for a daily schedule (the explicit default),
  or a cron expression such as `* * * * *`. Validate with the config validator
  after any change (above).
- **CI must run on `renovate/**` branch pushes**: the shared preset
  (`github>home-operations/renovate-presets`) enables `internalChecksFilter` —
  Renovate pushes the update branch, then waits for status checks to pass on that
  branch before opening the PR. If a check workflow only triggers on
  `pull_request` (and push to `main`), the checks never run on the branch
  (no PR exists yet to trigger them), so the update stalls in the dashboard's
  "Pending Status Checks" section forever and no PR is ever opened. Every check
  workflow (`flate.yaml`, `zizmor.yaml`) therefore also has
  `push: branches: [renovate/**]`.
- **Stale Docker Hub tags on linuxserver images**: `linuxserver/lidarr` and
  `linuxserver/qbittorrent` both carry ancient tags on Docker Hub that coerce
  into semver values above the real latest release (`8.1.2135`, `20.04.1`).
  Renovate picks the highest valid semver tag as "latest", so it proposed those
  versions. `allowedVersions` pins each image to its current major (`/^3\./`,
  `/^5\./`); bump the pin when the app crosses a major, otherwise Renovate
  stops proposing updates for that image.
- **`allowedVersions` regexes must use the `/regex/` form**: a bare string
  like `"^3\\."` is treated as a **semver range**, not a regex. An
  unparseable value invalidates the **whole** config — Renovate opens an
  "Action Required: Fix Renovate Configuration" issue and stops creating
  PRs entirely. Write regex pins as `"/^3\\./"` (slash-wrapped); the config
  validator does not catch this one, so verify the value against the pinned
  Renovate version's lookup/filter code path before shipping.
- **GitHub can deactivate a workflow's `schedule` trigger**: cron runs stop
  firing silently (only a few scattered `schedule` runs left in the run
  history) while `workflow_dispatch` runs keep working. Per the GitHub docs,
  a commit that changes the `cron` schedule by a user with `write` access
  re-activates the deactivated workflow — fix it by changing the cron string
  to a semantically identical one (e.g. `*/30 * * * *` → `0,30 * * * *`).
- **`minimumReleaseAge` requires `Statuses: write` on the bot token**: any
  package rule with `minimumReleaseAge` makes Renovate's `internalChecksFilter`
  POST an internal `renovate/stability-days` status check via the **legacy**
  `/repos/{owner}/{repo}/statuses/{sha}` endpoint. If the bot's fine-grained
  PAT lacks `Statuses: Read and write`, that POST fails with 403 "Resource not
  accessible by personal access token", and Renovate maps that 403 to
  `repository-changed` — **aborting the entire repository run** after
  opening/updating PRs but before auto-merge. Symptom: PRs pile up unmerged
  (even trivial minor bumps) while every run "succeeds" with a silent
  `Repository changed, bailing` in the log. The config validator does not
  catch this. (2026-11-16: this is what broke auto-merge for the whole repo;
  fixed by rotating `RENOVATE_BOT_TOKEN` to a PAT with `Statuses: Read and
  write` — fine-grained PATs are immutable, so a new token is required.)
- **Auto-merge lands on the run AFTER the PR is created**: when a run makes a
  new commit on a branch, `processBranch` skips `checkAutoMerge` and defers
  the merge; the next run finds the branch up-to-date, checks the CI results,
  and merges if green. A fresh PR therefore cannot merge in the same run that
  created it — expect a one-run delay (with the 30-minute cadence: ~30
  minutes). This is by design, not a bug.
- **The repo's "Allow auto-merge" setting gates every `automergeType: "pr"`
  auto-merge**: Renovate's GitHub-native auto-merge checks the repo's
  `allow_auto_merge` flag and **silently skips** enabling it when off (only a
  debug-level log, "GitHub-native automerge: not enabled in repo settings") —
  every run looks successful while low-risk PRs pile up unmerged. Keep the
  setting enabled (enabled 2026-12-19). The required status checks
  (`Flate - Success`, `Zizmor` in the `protect main` ruleset) are what make
  auto-merge wait for CI; without required checks GitHub merges immediately
  when auto-merge is enabled, even with red checks. Renovate also only
  re-attempts auto-merge when it pushes new commits to a branch — pre-existing
  PRs are not retried automatically.
- **Kubernetes components are excluded from auto-merge** (`automerge: false`
  rule for `ghcr.io/siderolabs/kubelet` in `.renovaterc.json5`): kubelet bumps
  are coordinated Kubernetes upgrades (Use Case 2) and always need a human.
- **`migration/**` is excluded from Renovate entirely** (`matchFileNames:
  ["migration/**"]` + `enabled: false` in `.renovaterc.json5`): those
  docker-compose stacks are documentation-only and their image tags are pinned
  to the versions each stack was tested with, so Renovate bumps there are
  noise (PR #876 mariadb 10.11 → 13.1 was closed in favor of this rule).

## Approval-Label Auto-Merge (all repos)

`.github/workflows/auto-merge.yaml` is deployed to every rafelbev repo and
implements human-approved auto-merge for PRs outside the Renovate path.

### How it works

- **Trigger**: `pull_request` events `labeled` / `unlabeled` / `synchronize`.
  The workflow never checks out or executes PR code — it only calls the
  GitHub API with the job token (`contents: write` for the merge,
  `pull-requests: write` for comments, `checks: read` + `statuses: read` for
  reading check results). Fork PRs get a read-only token and
  are excluded; every repo here uses same-repo branches.
- **Approval label**: `auto-merge` (green). Adding it runs the gates; a push
  re-runs them while the label is on. Removing the label is a no-op — there
  is never a pending auto-merge to cancel (merges are immediate).
- **Gate 1 — checks**: every check must be green (a PR with no checks counts
  as green). Pending checks are waited for up to 10 minutes; red or still
  pending PRs get a comment and no auto-merge.
- **Gate 2 — risk**: the diff must stay within the size caps (default 25
  files / 800 lines) and touch none of the high-risk paths: GitHub workflows,
  the config file itself, `*.sops.yaml`, secrets, `talos/`, `bootstrap/`,
  Dockerfiles, migrations. High-risk PRs get a comment naming what held the
  rating and are merged manually if acceptable.
- **Outcome**: both gates pass → the PR is merged immediately via the REST
  merge endpoint (`PUT /pulls/{n}/merge`, method fallback squash → merge →
  rebase). There is no queued native auto-merge: the Actions token cannot
  use GraphQL `mergePullRequest`/`enablePullRequestAutoMerge` ("Resource not
  accessible by integration"), so the workflow's own green-checks gate is
  what makes "green before merge" true — verified end-to-end 2026-12-26 on
  a public (sandbox) and a private (coros-sync) repo.

### Per-repo configuration

`.github/auto-merge.yaml` on the default branch overrides the defaults:
`label`, `method` (squash|merge|rebase), `max_files`, `max_lines`,
`deny_paths` (bash globs — `*` matches `/`; replaces the default list).
Where label-sync runs (garage-ops), the approval label must be listed in
`.github/labels.yaml` — `delete-other-labels: true` removes labels not listed.

### Pitfalls

- **The Actions token cannot use GraphQL auto-merge anywhere**:
  `enablePullRequestAutoMerge`/`mergePullRequest` fail with "Resource not
  accessible by integration" even with `pull-requests: write` and the repo
  default at write (verified 2026-12-26 on sandbox: REST merge works, GraphQL
  does not). That is why the workflow merges via REST. Related: GitHub also
  gates the repo's `allow_auto_merge` setting behind Pro on private repos
  (the API silently no-ops there), and Renovate's `automergeType: "pr"` has
  the same dependency — its native auto-merge only works on public repos.
- **Fork PRs cannot be auto-merged by this workflow** (read-only token) —
  they fail with a visible error; merge them manually.
- **Renovate PRs are unaffected**: their auto-merge is governed by
  `.renovaterc.json5` (see above); this workflow is the human-approval path
  for everything else.
- **Rollout to new repos**: copy the workflow file (and the label, where
  label-sync runs). No repo settings are required — the REST merge needs only
  the job's `pull-requests: write`. The 2026-12-26 rollout covered all
  non-fork repos; forks were skipped deliberately.

## Important Files Reference

| File                                                   | Purpose                                  |
| ------------------------------------------------------ | ---------------------------------------- |
| `talos/topf.yaml`                                      | Node inventory, versions, kernel modules |
| `talos/secrets.sops.yaml`                              | Talos cluster secrets                    |
| `.sops.yaml`                                           | SOPS encryption configuration            |
| `.mise/config.toml`                                    | Tool versions                            |
| `justfile`                                             | Task runner recipes                      |
| `kubernetes/flux/cluster/ks.yaml`                      | Top-level Flux Kustomization             |
| `kubernetes/components/sops/cluster-secrets.sops.yaml` | Shared cluster secrets                   |
| `talos/SPECIFICATION.md`                               | Talos schematic specification            |

## When in Doubt

1. Check the Flux status first — most issues are Flux sync problems
2. Check the pod logs and events
3. Review the relevant just recipes
4. Consult the Talos and Flux documentation
5. If all else fails, check the GitHub repository's Discussions and Issues
