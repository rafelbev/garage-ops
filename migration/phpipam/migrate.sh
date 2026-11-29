#!/usr/bin/env bash
#
# migrate.sh — phpIPAM: k3s -> TrueNAS docker-compose migration
#
# Runs on the workstation (the same place migrate.sh for database
# consolidation runs). phpIPAM is split into two independent stacks on
# TrueNAS:
#
#   1. A reusable MySQL/MariaDB stack (../mysql) — deployed on its own.
#   2. The phpIPAM stack (this folder) — web + cron only, referring to the
#      database by external host:port (DB_HOST), the same way the
#      database-consolidation apps refer to K3S_HOST.
#
# The k3s source's external DB is unreachable (see README.md), so this is
# a fresh install; the `import` mode is best-effort if the old DB is ever
# recovered.
#
# Usage:
#   ./migrate.sh status              # show k3s source + TrueNAS target state
#   ./migrate.sh preflight           # check TrueNAS reachable + external DB up
#   ./migrate.sh deploy              # print the two-stack deployment steps
#   ./migrate.sh verify              # check the deployed stack from the workstation
#   ./migrate.sh import              # best-effort: dump old DB -> import into MySQL stack
#
set -euo pipefail

# --- Configuration -------------------------------------------------------
TRUENAS_HOST="${TRUENAS_HOST:-172.20.17.150}"
TRUENAS_SSH_PORT="${TRUENAS_SSH_PORT:-22}"
PHPIPAM_HTTP_PORT="${PHPIPAM_HTTP_PORT:-18080}"

# External database (the reusable MySQL stack in ../mysql).
DB_HOST="${DB_HOST:-$TRUENAS_HOST}"
DB_PORT="${DB_PORT:-3306}"
DB_USER="${DB_USER:-app}"
DB_NAME="${DB_NAME:-phpipam}"

# Old k3s phpIPAM source (for `status` / `import` only).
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

port_open() { # host port
  local host="$1" port="$2"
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
  echo "=== phpIPAM targets (TrueNAS) ==="
  if port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT"; then ok "TrueNAS $TRUENAS_HOST SSH port open"
  else warn "TrueNAS $TRUENAS_HOST SSH port not reachable"; fi
  if port_open "$DB_HOST" "$DB_PORT"; then ok "external DB $DB_HOST:$DB_PORT is OPEN (MySQL stack deployed?)"
  else warn "external DB $DB_HOST:$DB_PORT not up (deploy the MySQL stack first)"; fi
  if port_open "$TRUENAS_HOST" "$PHPIPAM_HTTP_PORT"; then ok "phpIPAM web UI $TRUENAS_HOST:$PHPIPAM_HTTP_PORT is OPEN (deployed?)"
  else warn "phpIPAM web UI $TRUENAS_HOST:$PHPIPAM_HTTP_PORT not up (not deployed yet, or different port)"; fi
}

cmd_preflight() {
  log "preflight: TrueNAS reachability"
  port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT" || die "TrueNAS $TRUENAS_HOST:$TRUENAS_SSH_PORT not reachable"
  ok "TrueNAS $TRUENAS_HOST reachable"

  log "preflight: external DB reachable (the reusable MySQL stack)"
  if port_open "$DB_HOST" "$DB_PORT"; then
    ok "external DB $DB_HOST:$DB_PORT is reachable — phpIPAM can connect"
  else
    warn "external DB $DB_HOST:$DB_PORT NOT reachable — deploy the MySQL stack (../mysql) first"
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
phpIPAM deployment on TrueNAS ($TRUENAS_HOST) — two stacks
==========================================================

phpIPAM is split into two independent docker-compose stacks. Deploy the
database first, then the app. Both are deployed by hand on TrueNAS, the same
way the database consolidation is deployed.

--- Stack 1: reusable MySQL database (../mysql) ---

  1. Copy the mysql folder to TrueNAS:
       scp -r "$SCRIPT_DIR/../mysql" root@$TRUENAS_HOST:/mnt/tank/apps/mysql/

  2. Create its .env and start it:
       cd /mnt/tank/apps/mysql
       cp .env.example .env
       # edit .env: MARIADB_ROOT_PASSWORD, MYSQL_PASSWORD, MYSQL_PORT (3306)
       docker compose up -d

--- Stack 2: phpIPAM (web + cron) ---

  3. Copy this folder to TrueNAS:
       scp -r "$SCRIPT_DIR" root@$TRUENAS_HOST:/mnt/tank/apps/phpipam/

  4. Create its .env and start it:
       cd /mnt/tank/apps/phpipam
       cp .env.example .env
       # edit .env: DB_HOST=$TRUENAS_HOST, DB_PORT=3306, DB_USER, DB_PASSWORD,
       # DB_NAME=phpipam, PHPIPAM_HTTP_PORT=18080
       docker compose up -d

  5. First-run install (one-time, in a browser):
       open http://$TRUENAS_HOST:$PHPIPAM_HTTP_PORT/
       - phpIPAM shows its install wizard (the DB is empty on first run).
       - The database connection is pre-filled from the env vars; complete
         the wizard and create the admin account. This creates the schema.

  6. Verify from the workstation:
       $0 verify

Notes:
  - The web UI is published on host port $PHPIPAM_HTTP_PORT (container 80).
  - phpIPAM reaches the DB at $DB_HOST:$DB_PORT — an external address, so the
    two stacks stay independent (and the DB stack is reusable by other apps).
  - If you later recover the old k3s DB, run: $0 import
EOF
}

cmd_verify() {
  log "verify: TrueNAS reachable"
  port_open "$TRUENAS_HOST" "$TRUENAS_SSH_PORT" || die "TrueNAS $TRUENAS_HOST not reachable"
  ok "TrueNAS reachable"

  log "verify: external DB reachable"
  port_open "$DB_HOST" "$DB_PORT" || warn "external DB $DB_HOST:$DB_PORT not up — phpIPAM will not connect"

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
    *) warn "web UI returned unexpected HTTP $code — check the MySQL stack health on TrueNAS" ;;
  esac
}

cmd_import() {
  # Best-effort data import. Only meaningful if the old k3s external DB is
  # reachable AND has data. Dumps the old phpipam DB and loads it into the
  # reusable MySQL stack's MariaDB.
  log "import: locating a reachable old k3s DB"
  local old_host=""
  for h in "${K3S_DB_HOSTS[@]}"; do
    if port_open "$h" 3306; then old_host="$h"; break; fi
  done
  [ -n "$old_host" ] || die "no old k3s DB reachable — nothing to import (fresh install stands)"
  ok "old k3s DB reachable at $old_host:3306"

  log "import: dumping old phpipam DB"
  command -v mysql >/dev/null 2>&1 || die "mysql client not found on workstation (needed for import)"
  local dump="$SCRIPT_DIR/phpipam-old.sql"
  mysql -h "$old_host" -P 3306 -u "$K3S_DB_USER" -p"$K3S_DB_PASS" \
    --databases --add-drop-database --routines --triggers phpipam \
    > "$dump" 2>/dev/null || die "dump failed from $old_host"
  ok "dumped to $dump ($(du -h "$dump" | cut -f1))"

  log "import: loading into the reusable MySQL stack (via ssh + docker exec)"
  ssh root@"$TRUENAS_HOST" "
    set -e
    docker exec -i mysql mysql -u $DB_USER -p'${DB_PASSWORD}' $DB_NAME < -
  " < "$dump" || die "import into the MySQL stack failed"
  ok "import complete — verify with: $0 verify"
}

usage() {
  cat <<EOF
phpIPAM migration (k3s -> TrueNAS docker-compose, two stacks)

Usage: $0 <command>

Commands:
  status     Show k3s source state + TrueNAS DB/web state
  preflight  Check TrueNAS reachability, external DB up, compose file, .env
  deploy     Print the two-stack deployment steps
  verify     Verify the deployed stack from the workstation
  import     Best-effort: dump the old k3s DB and load it into the MySQL stack

Environment overrides:
  TRUENAS_HOST (default $TRUENAS_HOST)
  DB_HOST (default $DB_HOST)  DB_PORT (default $DB_PORT)
  DB_USER (default $DB_USER)  DB_NAME (default $DB_NAME)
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
