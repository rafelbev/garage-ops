# Custom tool images (private repo → GHCR → cluster)

Pattern for workloads that need a tool missing from a public base image.
First instance: `rafelbev/kuberhealthy-checks` (python:alpine + curl baked
in), consumed by the kuberhealthy `nodes-ready` / `pods-not-stuck` checks
(see `kubernetes/apps/kuberhealthy/README.md`).

## When to use this

When a check/workload needs a binary that is not in a public base image and
installing it **at runtime** is fragile. The kuberhealthy checks originally
ran `apk add curl` from the public Alpine mirror in every fresh checker pod;
transient mirror/DNS failures crashed the checks and produced false "node
unhealthy" alerts (2026-12, `nodes-ready` ~17% / `pods-not-stuck` ~38%
historical failure rate). Baking the tool into a purpose-built image removes
the runtime dependency: checks are deterministic and start faster.

Runtime package installation (apk/apt/pip at pod start) should be the last
resort — every run becomes a dependency on mirror availability, and failures
are opaque unless the script surfaces the installer's stderr.

## Strategy

1. **Private repo** `rafelbev/<tool>-checks` containing only:
    - `Dockerfile` — public base + the tool installed at **build** time.
    - `.github/workflows/build.yaml` — GitHub-hosted runner (`ubuntu-latest`),
      `docker/build-push-action` with `permissions: packages: write` and
      GITHUB_TOKEN login; `docker/metadata-action` tags: semver `{{version}}`
      from `v*` tags, `latest` from `main`.
    - `README.md` — what the image is and how to release it.
2. **Release** by pushing an immutable tag:
   `git tag -a vX.Y.Z -m "release: X.Y.Z" && git push origin vX.Y.Z`
   → publishes `ghcr.io/rafelbev/<tool>-checks:<X.Y.Z>` (and `:latest` from
   main). Rebuild when the base image is bumped or a CVE needs a rebuild.
3. **Private package → pull secret.** The package is private, so every
   consuming **namespace** needs its own copy of `ghcr-pull-secret`
   (`kubernetes.io/dockerconfigjson`, sops-encrypted, referenced by
   `imagePullSecrets` in the pod spec). Secrets are namespaced — one per
   namespace, same dockerconfigjson content. The token is a **classic** PAT
   with `read:packages` (fine-grained PATs hit GitHub permission issues for
   package reads). Reuse the existing news-briefing secret's dockerconfigjson
   when creating a new copy (decrypt → copy value → encrypt at the new
   path); never print the value.
4. **Consumers pin the immutable `<X.Y.Z>` tag**, never `latest` (latest
   moves on every main push and would reach the cluster unreviewed).
5. **Not Renovate-tracked** (self-built image; Renovate has no registry
   auth for it here). Bump manually: cut a new tag upstream, edit the pin
   in the consuming manifest. Add a Renovate rule only if the image starts
   changing often (precedent: news-briefing's `ghcr.io/rafelbev/...` rule).

## Verification recipe (pre-merge)

1. Registry-side: token exchange with the pull credentials
   (`GET https://ghcr.io/token?scope=repository:<owner>/<repo>:pull`, HTTP
   basic auth — the docker-login flow classic PATs require), then
   `GET /v2/<owner>/<repo>/tags/list` → expect the new tag. Manifest fetches
   need an explicit `Accept:` header (oci/docker manifest media types) or
   GHCR answers 404.
2. In-cluster: a probe pod **in the consuming namespace** with
   `imagePullSecrets` → expect Running. (A pod in another namespace, e.g.
   `default`, fails: the secret is namespaced, and stray pods there are GC'd
   within seconds.)
3. End-to-end for kuberhealthy checks: apply a renamed copy of the
   HealthCheck (`kubectl apply -n kuberhealthy -f <copy>`) → expect
   `status.ok=true` and a Completed checker pod → delete the copy.

## Rotation / alternatives

- **Token rotation:** rotate the classic PAT in GitHub, then update the
  dockerconfigjson in every consuming namespace's sops secret
  (decrypt → edit → re-encrypt; Flux picks it up on the next reconcile).
  A dead token shows up as `ImagePullBackOff` with GHCR 404/401.
- **Public package:** if the image content is benign (no secrets, no
  infra details), making the GHCR package public removes the pull-secret
  dependency entirely (and its rotation risk). Tradeoff: the image metadata
  becomes world-readable. The repo stays private either way.
