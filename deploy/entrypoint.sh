#!/usr/bin/env sh
set -eu

CONFIG_PATH="${WPRS_CONFIG:-/srv/wprs/wprs.toml}"
PORT="${PORT:-8080}"

# When no wprs.toml is mounted (for example on Cloudflare Containers, Railway,
# Render, or Fly.io), generate one in /tmp/wprs.toml from environment variables.
if [ ! -f "$CONFIG_PATH" ]; then
  CONFIG_PATH="/tmp/wprs.toml"
  DB_URL="${WPRS_DATABASE_URL:-${DATABASE_URL:-${POSTGRES_URL:-}}}"
  DB_PREFIX="${WPRS_DB_PREFIX:-wp_}"
  STORAGE_DRIVER="${WPRS_STORAGE_DRIVER:-local}"
  if [ "$STORAGE_DRIVER" = "local" ] && [ -n "${BLOB_READ_WRITE_TOKEN:-}" ]; then
    STORAGE_DRIVER="vercel_blob"
  elif [ "$STORAGE_DRIVER" = "local" ] && [ -n "${R2_BUCKET:-${S3_BUCKET:-}}" ]; then
    STORAGE_DRIVER="s3"
  fi

  # Derive deterministic 64-hex keys from WPRS_SECRET_SEED if set (recommended
  # so login cookies survive container restarts), else generate random keys.
  gen_key() {
    label="$1"
    if [ -n "${WPRS_SECRET_SEED:-}" ]; then
      printf '%s:%s' "$WPRS_SECRET_SEED" "$label" | sha256sum | cut -d' ' -f1
    else
      od -An -tx1 -N32 /dev/urandom | tr -d ' \n'
    fi
  }

  {
    echo "[database]"
    if [ -n "$DB_URL" ]; then
      printf 'url = "%s"\n' "$DB_URL"
    else
      echo 'driver = "sqlite"'
      echo 'path = "/srv/wprs/wp-content/uploads/site.sqlite"'
    fi
    printf 'prefix = "%s"\n' "$DB_PREFIX"
    echo "pool_max = 16"
    echo ""
    echo "[storage]"
    printf 'driver = "%s"\n' "$STORAGE_DRIVER"
    echo ""
    echo "[cache]"
    echo "shared = true"
    echo "page_cache = true"
    echo ""
    echo "[server]"
    echo "compression = true"
    echo "bundle_admin_scripts = true"
    echo ""
    echo "[mail]"
    echo 'transport = "log"'
    echo 'log_path = "/tmp/wprs-mail.jsonl"'
    echo ""
    echo "[wordpress]"
    printf 'AUTH_KEY = "%s"\n' "$(gen_key AUTH_KEY)"
    printf 'SECURE_AUTH_KEY = "%s"\n' "$(gen_key SECURE_AUTH_KEY)"
    printf 'LOGGED_IN_KEY = "%s"\n' "$(gen_key LOGGED_IN_KEY)"
    printf 'NONCE_KEY = "%s"\n' "$(gen_key NONCE_KEY)"
    printf 'AUTH_SALT = "%s"\n' "$(gen_key AUTH_SALT)"
    printf 'SECURE_AUTH_SALT = "%s"\n' "$(gen_key SECURE_AUTH_SALT)"
    printf 'LOGGED_IN_SALT = "%s"\n' "$(gen_key LOGGED_IN_SALT)"
    printf 'NONCE_SALT = "%s"\n' "$(gen_key NONCE_SALT)"
  } > "$CONFIG_PATH"
  chmod 600 "$CONFIG_PATH"
fi

if [ "$#" -gt 0 ]; then
  exec /usr/local/bin/wprs "$@"
fi

exec /usr/local/bin/wprs serve \
  --config "$CONFIG_PATH" \
  --listen "0.0.0.0:${PORT}" \
  --root /srv/wprs
