# headroom

[Headroom](https://docs.headroomlabs.ai) is an OpenAI/Anthropic-compatible
compression proxy. It is deployed here as a guardrail in front of litellm:
litellm points its upstream at headroom and headroom compresses context
before the model call.

## Deployment

Deployed from the official Docker image
`ghcr.io/headroomlabs-ai/headroom` (versioned release tag, tracked by
Renovate) using the proxy settings from the Docker-native install
documentation:

- <https://docs.headroomlabs.ai/docs/docker-install>
- compose reference: `docker/docker-compose.native.yml` in the upstream repo

The compose file's `proxy` service is the reference implementation:
entrypoint `headroom proxy`, port 8787, token-gated bind, and the
`/tmp/headroom-home/.headroom` state root. The compose bind mount of the
host's `~/.headroom` becomes the `headroom-home` iSCSI PVC (single writer,
`truenas-iscsi`); the host-side workspace becomes an `emptyDir`.

## Configuration

| Setting | Value                                                                        |
| ------- | ---------------------------------------------------------------------------- |
| Image   | `ghcr.io/headroomlabs-ai/headroom:0.45.0` (pinned to the release tag)        |
| Port    | 8787 (`Service/headroom`, ClusterIP — in-cluster only, no HTTPRoute)         |
| Token   | `HEADROOM_PROXY_TOKEN` from `Secret/headroom` (sops-encrypted)               |
| State   | `PVC/headroom-home` (1Gi, `truenas-iscsi`) at `/tmp/headroom-home/.headroom` |

The proxy requires a bearer token on a non-loopback bind, so the token is
also the access control for in-cluster clients.

## litellm integration

litellm is configured to use headroom as a proxy by setting the upstream
base URL to `http://headroom.headroom.svc.cluster.local:8787/v1` with the
`HEADROOM_PROXY_TOKEN` as the API key. That wiring is managed outside this
manifest.

## Verification

```bash
kubectl -n headroom get pods
kubectl -n headroom exec deploy/headroom -- curl -s http://localhost:8787/health
```

`/health` reports the active profile/preset/runtime.
