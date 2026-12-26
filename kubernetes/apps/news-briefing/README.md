# News Briefing backend

Self-hosted backend for the News Briefing Android app
([rafelbev/news-briefing](https://github.com/rafelbev/news-briefing)): pairs
devices to accounts, ingests articles per topic (RSS + optional NewsAPI +
optional Firecrawl web search),
summarizes them with an LLM, ranks them, and pushes new high-ranked stories to
ntfy. Exposed at `news.garage.neo-tix.com`.

## Architecture

- **Deployment `news-briefing`** (1 replica, `Recreate`-safe RollingUpdate, no
  PVC) — `ghcr.io/rafelbev/news-briefing-backend:0.4.0`, the **release tag**
  published by the upstream repo's `backend-release.yml` when its `vX.Y.Z` tag
  lands (the tag mirrors the Android APK version). Release tags are immutable,
  so `imagePullPolicy: IfNotPresent` is safe. Upgrades are continuous delivery:
  a Renovate rule (`.renovaterc.json5`) auto-merges the bump PR to each new
  release tag — no manual edit here.
- **Stateless app** — all durable state is external: Postgres (JPA,
  `ddl-auto: update` creates the schema on first boot) and Redis (dedupe
  hashes, AI cache, vote scores).
- **Postgres** — the consolidated instance at `172.20.17.150:5432`
  (database `briefing`, role `briefing`; see
  `migration/database-consolidation/README.md`). The role owns the database,
  so JPA-created tables are owned by the service user.
- **Redis** — shared out-of-cluster Redis, **database index 4** (see
  `docs/redis.md`). The app reads `REDIS_HOST`/`REDIS_PORT` only; the index and
  password come via Spring's standard overrides `SPRING_DATA_REDIS_DATABASE` /
  `SPRING_DATA_REDIS_PASSWORD` (without the database override the app would
  default to db0 — immich's).
- **LLM** — the in-cluster LiteLLM proxy (`https://litellm.garage.neo-tix.com/v1`,
  model `garage/qwen3.8:27B`), master key reused from the `litellm` secret
  (no rotation — precedent from the LiteLLM migration).
- **ntfy** — the in-cluster ntfy (`https://ntfy.garage.neo-tix.com`, host
  process on 172.20.17.17:8084).
- **Exposure** — HTTPRoute `news.garage.neo-tix.com` on `envoy-external`.
  **Not** authelia-gated: the API authenticates itself (device tokens from
  `POST /api/pair`; only `/api/pair` is unauthenticated). Wildcard cert +
  wildcard A record already cover the hostname.

## Configuration

| Env var                      | Value                                                | Notes                                                                   |
| ---------------------------- | ---------------------------------------------------- | ----------------------------------------------------------------------- |
| `DATABASE_URL`               | `jdbc:postgresql://172.20.17.150:5432/briefing`      | consolidated Postgres                                                   |
| `DATABASE_USER`              | `briefing`                                           |                                                                         |
| `DATABASE_PASSWORD`          | sops (`news-briefing-secrets` → `database-password`) |                                                                         |
| `REDIS_HOST` / `REDIS_PORT`  | `redis.intranet.neo-tix.com` / `6379`                | shared Redis                                                            |
| `SPRING_DATA_REDIS_PASSWORD` | sops (`redis-password`)                              | Spring override for `spring.data.redis.password`                        |
| `SPRING_DATA_REDIS_DATABASE` | `4`                                                  | one logical DB per app (docs/redis.md)                                  |
| `ADMIN_PAIRING_KEY`          | sops (`admin-pairing-key`)                           | provisions the first one-time pairing key (stored only as SHA-256 hash) |
| `LLM_BASE_URL`               | `https://litellm.garage.neo-tix.com/v1`              | OpenAI-compatible                                                       |
| `LLM_API_KEY`                | sops (`llm-api-key`)                                 | litellm master key                                                      |
| `LLM_MODEL`                  | `garage/qwen3.8:27B`                                 |                                                                         |
| `NTFY_BASE_URL`              | `https://ntfy.garage.neo-tix.com`                    | publishes to `POST {base}/<topic>`                                      |
| `FIRECRAWL_ENABLED`          | `true`                                               | enables the Firecrawl search provider                                   |
| `FIRECRAWL_BASE_URL`         | `https://firecrawl.garage.neo-tix.com`               | self-hosted Firecrawl (see `kubernetes/apps/firecrawl`)                 |
| `FIRECRAWL_API_VERSION`      | `v2`                                                 | the instance serves `/v2` (verified)                                    |
| `FIRECRAWL_API_KEY`          | sops (`firecrawl-api-key`)                           | provider enabled by key; no app-level auth on the Firecrawl side        |
| `TZ`                         | `Europe/Malta`                                       |                                                                         |

Everything else (ingestion cron, ranking weights, timeouts) uses the app
defaults — see the upstream `backend/README.md` config table.

## One-time provisioning (before first boot)

The `briefing` role/database must exist on the consolidated Postgres
(superuser access — run once):

```sql
CREATE ROLE briefing LOGIN PASSWORD '<database-password from news-briefing-secrets>';
CREATE DATABASE briefing OWNER briefing;
```

The app creates its own tables on boot (`ddl-auto: update`).

## Pairing a device

`ADMIN_PAIRING_KEY` provisions the first one-time pairing key at startup.
Pair the Android app with `POST /api/pair {"pairingKey": "<key>"}` (returns
`deviceToken` + `accountToken`). Additional keys are created by the app's
admin flow once paired.

## Pitfalls

- **The GHCR package is private** — the pod pulls via the sops-encrypted
  `ghcr-pull-secret` (`kubernetes.io/dockerconfigjson`, referenced by
  `imagePullSecrets`). The token is a **classic** PAT with `read:packages`
  (fine-grained PATs hit GitHub permission issues for package reads); classic
  PATs authenticate to GHCR's token endpoint via HTTP basic auth — the
  docker-login flow a `docker-registry` secret uses. Verified: token exchange
    - `manifests/latest` → 200. If the package ever becomes public, the secret
      can be dropped.
- **LiteLLM 1.114.x auth regression (2026-12):** the Rust auth bridge rejects
  every key (master and virtual alike) with `401 Malformed API Key` — verified
  from inside the litellm pod against localhost. LLM calls therefore fail and
  the app degrades gracefully (`LlmClient` logs a warning and leaves articles
  un-summarized; empty key = calls skipped entirely). Re-verify LLM summaries
  once litellm auth is fixed; no config change needed here.
- **Redis index:** the app has no `spring.data.redis.database` default of its
  own — `SPRING_DATA_REDIS_DATABASE=4` is what keeps it off db0. Don't drop it.
- **Deploy on release tags, not `latest`:** upstream republishes `latest` on
  every push to `main` (`docker-publish.yml`), so a rolling build reaches the
  cluster on the next pod restart with no review. The deployment tracks the
  versioned `X.Y.Z` tag from `backend-release.yml` instead.
- **Bumping the tag is automated (continuous delivery):** a Renovate rule
  (`.renovaterc.json5`, package `ghcr.io/rafelbev/news-briefing-backend`) opens
  a bump PR to each new release tag and auto-merges it once CI is green — the
  cluster follows the latest release within one Renovate cycle (~30 min). The
  rule is scoped to this package only, so if it ever misbehaves the bump simply
  falls back to a manual merge. Majors stay manual. Manual fallback: confirm the
  tag exists (`gh release view <tag>`), then edit the tag here. A tag missing
  from GHCR leaves the pod in `ImagePullBackOff`.
- **`backend-release.yml` also re-pushes `latest`/`sha-*`** from the release
  build, so the release tag and `latest` can differ from what a plain main push
  published — never read `latest` as "the release".
- **Probes are TCP-only** — the image has no Spring Boot Actuator, so there is
  no HTTP health endpoint to probe.
