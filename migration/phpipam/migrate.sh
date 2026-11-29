#!/usr/bin/env bash
#
# migrate.sh — phpIPAM: k3s -> TrueNAS docker-compose migration
#
# Runs on the workstation (the same place migrate.sh for database
# consolidation runs). The phpIPAM database is self-contained in the
# compose stack, so there is no cross-host data transfer in the normal
# path — the k3s source's external DB is unreachable (see README.md), so
# this is effectively a fresh, self-contained deployment. The `import`
# mode is best-effort: if the old external DB is reachable again, dump
# it and load it into the new TrueNAS stack.
#
# Usage:
#   ./migrate.sh status              # show k3s source + TrueNAS target state
#   ./migrate.sh preflight           # check TrueNAS is reachable + old-DB data
#   ./migrate.sh deploy              # print the deployment steps to run on TrueNAS
#   ./migrate.sh verify              # check the deployed stack from the workstation
#   ./migrate.sh import              # best-effort: dump old DB -> import into new
#
set -euo pipefail

# --- Configuration -------------------------------------------------------
TRUENAS_HOST="${TRUENAS_HOST:-172.20.17.150}"
TRUENAS_SSH_PORT="${TRUENAS_SSH_PORT:-22}"
PHPIPAM_HTTP_PORT="${PHPIPAM_HTTP_PORT:-18080}"

# Old k3s phpIPAM source.
K3S_KUBECONFIG="${K3S_KUBECONFIG:-$HOME/home.yaml}"
K3S_NS="${K3S_NS:-phpipam}"
K3S_DB_HOSTS=("172.20.0.26" "172.20.17.17")   # split-DNS answers for mysql.intranet.neo-tix.com
K3S_DB_USER="${K3S_DB_USER:-phpipam}"
K3S_DB_PASS="${K3S_DB_PASS:-q7fEQL0942rrfoXznpXM}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Helpers -------------------------------------------------------------
log()  { printf '\033[1;34m[%s]\033[0m %s\n' "$(date +%H:%M:%S)" "$*"; }
ok()   { printf '\033[1;32m[%s] OK:\033[0m %s\n' "$(date +%H:%M:%S)" "$*"; }
warn() { printf '\033[1;33m[%s] WARN:\033[0m %s\n' "$(date +%H:%M:%S)" "$*"; }
die()  { printf '\033[1;31m[%s] FAIL:\033[0m %s\n' "$(date +%H:%M:%S)" "$*" >&2; exit 1; }

port_open() { # host port [timeout]
  local host="$1" port="$2" t="${3:-4}"
  (exec 3<>"/dev/tcp/$host/$port") 2>/dev/null && { exec 3>&-; return 0; } || return 1
}

require_kubectl() {
  command -v kubectl >/dev/null 2>&1 || die "kubectl not found"
  [ -f "$K3S_KUBECONFIG" ] || die "k3s kubeconfig not found at $K3S_KUBECONFIG"
}

# --- Commands ------------------------------------------------------------
cmd_status() {
  echo "=== phpIPAM source (k3s) ==="
  if require_kubectl && KUBECONFIG="$K3S_KUBECONFIG" kubectl get ns "$K3S_NS" >/dev/null 2>&1; then
    KUBECONFIG="$K3S_KUBECONFIG" kubectl get pods,svc,deploy -n "$K3S_NS" 2>/dev/null \
      || warn "could not list k3s resources"
  else
    warn "k3s source not reachable (kubectl / kubeconfig / namespace)"
  fi

  echo
  echo "=== old external DB reachability (split-DNS candidates) ==="
  local found=0
  for h in "${K3S_DB_HOSTS[@]}"; do
    if port_open "$h" 3306; then ok "old DB $h:3306 is OPEN (data may be importable)"; found=1
    else warn "old DB $h:3306 not reachable"; fi
  done
  [ "$found" = 1 ] || warn "no old-DB candidate reachable — treating as no recoverable data"

  echo
  echo "=== phpIPAM target (TrueNAS) ==="
  if port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT"; then ok "TrueNAS $TRUENAS_HOST SSH port open"
  else warn "TrueNAS $TRUENAS_HOST SSH port not reachable"; fi
  if port_open "$TRUENAS_HOST" "$PHPIPAM_HTTP_PORT"; then ok "phpIPAM web UI $TRUENAS_HOST:$PHPIPAM_HTTP_PORT is OPEN (deployed?)"
  else warn "phpIPAM web UI $TRUENAS_HOST:$PHPIPAM_HTTP_PORT not up (not deployed yet, or different port)"; fi
}

cmd_preflight() {
  log "preflight: TrueNAS reachability"
  port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT" || die "TrueNAS $TRUENAS_HOST:$TRUENAS_SSH_PORT not reachable"
  ok "TrueNAS $TRUENAS_HOST reachable"

  log "preflight: old external DB data status (best-effort)"
  local found=0
  for h in "${K3S_DB_HOSTS[@]}"; do
    if port_open "$h" 3306; then ok "old DB $h:3306 reachable — data import possible"; found=1; break; fi
  done
  if [ "$found" = 0 ]; then
    warn "old external DB unreachable — the TrueNAS stack will be a fresh install."
    warn "This is expected: the k3s phpIPAM is currently broken (its DB is down/firewalled)."
  fi

  log "preflight: compose file present"
  [ -f "$SCRIPT_DIR/docker-compose.yaml" ] || die "docker-compose.yaml not found in $SCRIPT_DIR"
  ok "docker-compose.yaml present"

  log "preflight: .env present (required for docker compose up)"
  if [ -f "$SCRIPT_DIR/.env" ]; then ok ".env present"
  else warn ".env NOT present — create it from .env.example before deploying (see deploy)"; fi

  log "preflight complete"
}

cmd_deploy() {
  cat <<EOF
phpIPAM deployment on TrueNAS ($TRUENAS_HOST)
============================================

The stack is self-contained (web + cron + its own MariaDB). Deploy by
hand on the TrueNAS host, the same way the database consolidation is
deployed.

  1. Copy this folder to TrueNAS:
       scp -r "$SCRIPT_DIR" root@$TRUENAS_HOST:/mnt/tank/apps/phpipam/

  2. Create the .env on TrueNAS (secrets):
       cd /mnt/tank/apps/phpipam
       cp .env.example .env
       # edit .env: set MARIADB_ROOT_PASSWORD, MARIADB_PASSWORD,
       # and PHPIPAM_HTTP_PORT (default 18080).

  3. Start the stack:
       docker compose up -d

  4. First-run install (one-time, in a browser):
       open http://$TRUENAS_HOST:$PHPIPAM_HTTP_PORT/
       - phpIPAM shows its install wizard (the DB is empty on first run).
       - The database connection is pre-filled from the env vars; just
         complete the wizard and create the admin account.
       - This creates the schema in the local MariaDB. Done.

  5. Verify from the workstation:
       $0 verify

Notes:
  - The web UI is published on host port $PHPIPAM_HTTP_PORT (container 80).
  - The DB has no host port; it is reachable only inside the compose network.
  - If you later recover the old external DB, run: $0 import
EOF
}

cmd_verify() {
  log "verify: TrueNAS reachable"
  port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT" || die "TrueNAS $TRUENAS_HOST not reachable"
  ok "TrueNAS reachable"

  log "verify: phpIPAM web UI"
  local url="http://$TRUENAS_HOST:$PHPIPAM_HTTP_PORT/"
  local code
  # curl -w '%{http_code}' prints 000 when no HTTP response is received.
  code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "$url" 2>/dev/null)"
  if [ "$code" = "000" ] || [ -z "$code" ]; then
    die "no HTTP response from $url (stack not up? check on TrueNAS: docker compose ps)"
  fi
  ok "web UI $url returned HTTP $code"
  # phpIPAM returns 302 (redirect) or 200 once installed; 301/302 to
  # /index.php is normal. A 500 would indicate a DB problem.
  case "$code" in
    200|301|302|303|307|308) ok "web UI responding normally (HTTP $code)" ;;
    *) warn "web UI returned unexpected HTTP $code — check the db container health on TrueNAS" ;;
  esac
}

cmd_import() {
  # Best-effort data import. Only meaningful if the old external DB is
  # reachable AND has data. Dumps the old phpipam DB and loads it into the
  # new TrueNAS stack's MariaDB.
  log "import: locating a reachable old DB"
  local old_host=""
  for h in "${K3S_DB_HOSTS[@]}"; do
    if port_open "$h" 3306; then old_host="$h"; break; fi
  done
  [ -n "$old_host" ] || die "no old DB reachable — nothing to import (fresh install stands)"
  ok "old DB reachable at $old_host:3306"

  log "import: dumping old phpipam DB"
  # Requires a mysql client on the workstation.
  command -v mysql >/dev/null 2>&1 || die "mysql client not found on workstation (needed for import)"
  local dump="$SCRIPT_DIR/phpipam-old.sql"
  mysql -h "$old_host" -P 3306 -u "$K3S_DB_USER" -p"$K3S_DB_PASS" \
    --databases --add-drop-database --routines --triggers phpipam \
    > "$dump" 2>/dev/null || die "dump failed from $old_host"
  ok "dumped to $dump ($(du -h "$dump" | cut -f1))"

  log "import: loading into TrueNAS stack (via ssh + docker exec)"
  ssh root@"$TRUENAS_HOST" "
    set -e
    cd /mnt/tank/apps/phpipam
    # Stop the app so the import has a clean DB; load; restart.
    docker compose stop web cron 2>/dev/null || true
    docker exec -i phpipam-db mysql -u phpipam -p'${K3S_DB_PASS}' phpipam < -
  " < "$dump" || die "import into TrueNAS failed"
  ssh root@"$TRUENAS_HOST" "cd /mnt/tank/apps/phpipam && docker compose up -d"
  ok "import complete — verify with: $0 verify"
}

usage() {
  cat <<EOF
phpIPAM migration (k3s -> TrueNAS docker-compose)

Usage: $0 <command>

Commands:
  status     Show k3s source state + TrueNAS target state
  preflight  Check TrueNAS reachability, old-DB data status, compose file, .env
  deploy     Print the steps to deploy the stack on TrueNAS
  verify     Verify the deployed stack from the workstation
  import     Best-effort: dump the old external DB and load it into the new stack

Environment overrides:
  TRUENAS_HOST (default $TRUENAS_HOST)
  PHPIPAM_HTTP_PORT (default $PHPIPAM_HTTP_PORT)
  K3S_KUBECONFIG (default $K3S_KUBECONFIG)
EOF
}

case "${1:-}" in
  status)    cmd_status ;;
  preflight) cmd_preflight ;;
  deploy)    cmd_deploy ;;
  verify)    cmd_verify ;;
  import)    cmd_import ;;
  -h|--help|help) usage ;;
  "")        usage ;;
  *)         usage; exit 1 ;;
esac
