#!/bin/sh
# Railway wrapper for Keila: checks the variables, waits for Postgres, keeps uploads
# on the volume, and shows a page that says what is wrong instead of crash-looping.
set -u

NOTICE=/opt/railway/railway-notice.exs
log() { echo "[railway] $*"; }

# park MESSAGE: serve the notice page forever (deploy stays healthy, the page explains).
park() {
  log "$1"
  export RAILWAY_NOTICE="$1"
  exec elixir "$NOTICE" park
}

# --- variables -------------------------------------------------------------------------
skb="${SECRET_KEY_BASE:-}"
[ "${#skb}" -ge 64 ] ||
  park "SECRET_KEY_BASE must be at least 64 characters. The template generates one; restore it, or set a new random value of 64+ characters (changing it signs everyone out)."

case "${DB_URL:-}" in
  postgres://*|postgresql://*) ;;
  *) park "DB_URL must be a Postgres URL (postgresql://user:password@host:5432/db). The template sets it to \${{Postgres.DATABASE_URL}}." ;;
esac

[ -n "${URL_HOST:-}" ] ||
  park "URL_HOST is empty. Set it to the domain people open Keila on, without https:// (the template uses \${{RAILWAY_PUBLIC_DOMAIN}})."
case "$URL_HOST" in
  *://*|*/*) park "URL_HOST must be a bare domain such as keila.example.com, without https:// or a path (it is set to: $URL_HOST)." ;;
esac

# The first account is only created on a fresh database, and Keila rolls the
# whole schema back if it refuses the account, so check both values up front.
case "${KEILA_USER:-}" in
  ?*@?*.?*) ;;
  *) park "KEILA_USER must be the email address you sign in with (it is set to: '${KEILA_USER:-}')." ;;
esac
kpw="${KEILA_PASSWORD:-}"
[ "${#kpw}" -ge 10 ] ||
  park "KEILA_PASSWORD must be at least 10 characters (Keila's own rule). The template generates one; restore it or choose a longer one."

# --- memory ----------------------------------------------------------------------------
# Measured on Railway: Keila sits near 0.2 GB and the release needs ~150 MB just to boot.
MIN_MB="${KEILA_MIN_MEMORY_MB:-256}"
if [ -r /sys/fs/cgroup/memory.max ]; then
  max=$(cat /sys/fs/cgroup/memory.max)
  if [ "$max" != "max" ] && [ "$max" -lt $((MIN_MB * 1024 * 1024)) ] 2>/dev/null; then
    park "This service has $((max / 1024 / 1024)) MB of memory; Keila needs at least ${MIN_MB} MB. Raise the service's memory limit in Settings > Resources and redeploy."
  fi
fi

# --- system email ----------------------------------------------------------------------
# Keila refuses to boot without an SMTP relay for its own mails (password resets,
# new-user activation). Railway opens outbound SMTP on the Pro plan only, and the
# owner account never needs mail, so with no relay set we point it at a local
# port nobody listens on: Keila runs, those mails fail and are logged.
# Newsletters go out through Senders set up in the UI (SES, Postmark, Mailgun,
# SendGrid over HTTPS), which work on every plan.
if [ -z "${MAILER_SMTP_HOST:-}" ]; then
  log "MAILER_SMTP_HOST is not set: Keila's own emails (password reset, activation) are off. Newsletters use the Senders you add in Keila."
  export MAILER_SMTP_HOST=127.0.0.1 MAILER_SMTP_PORT=25 MAILER_SMTP_AUTH_METHOD=none MAILER_SMTP_TLS_MODE=none
fi
export MAILER_SMTP_FROM_EMAIL="${MAILER_SMTP_FROM_EMAIL:-keila@$URL_HOST}"

# --- uploads on the volume ---------------------------------------------------------------
export USER_CONTENT_DIR="${USER_CONTENT_DIR:-/data/uploads}"
mkdir -p "$USER_CONTENT_DIR" 2>/dev/null ||
  park "Cannot create $USER_CONTENT_DIR for uploads. Attach the volume at /data (the template does), or set USER_CONTENT_DIR to a writable path."

# --- wait for Postgres -------------------------------------------------------------------
hostport=$(echo "$DB_URL" | sed -E 's#^[a-z]+://([^@]*@)?##; s#[/?].*$##')
dbhost=${hostport%:*}
dbport=${hostport##*:}
[ "$dbport" = "$hostport" ] && dbport=5432
dbhost=$(echo "$dbhost" | tr -d '[]')
RAILWAY_NOTICE="Waiting for Postgres at $dbhost:$dbport. If this page stays, check that the Postgres service is running and that DB_URL points at it." \
  elixir "$NOTICE" wait "$dbhost" "$dbport"

# --- run Keila; on a crash show why, then try again -------------------------------------
child=""
trap '[ -n "$child" ] && kill -TERM "$child" 2>/dev/null; [ -n "$child" ] && wait "$child"; exit 0' TERM INT

tries=0
while :; do
  started=$(date +%s)
  /opt/app/bin/keila start &
  child=$!
  wait "$child"
  code=$?
  child=""
  [ $(( $(date +%s) - started )) -gt 600 ] && tries=0
  tries=$((tries + 1))
  pause=$((tries * 60)); [ "$pause" -gt 600 ] && pause=600
  log "Keila stopped with exit code $code (attempt $tries); showing the notice page and starting again in ${pause}s."
  if [ "$code" = 137 ]; then
    why="It was killed, most likely for running out of memory: raise the service's memory limit in Settings > Resources."
  else
    why="The reason is in this service's deploy logs just above this message: most often the database password in DB_URL is wrong, or the database was reset."
  fi
  RAILWAY_NOTICE="Keila stopped with exit code $code (attempt $tries). $why Keila starts again by itself in ${pause} seconds." \
    elixir "$NOTICE" park &
  child=$!
  sleep "$pause" &
  wait $!
  kill "$child" 2>/dev/null; wait "$child" 2>/dev/null
  child=""
  sleep 1
done
