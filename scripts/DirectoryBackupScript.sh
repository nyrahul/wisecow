#!/usr/bin/env bash


set -Eeuo pipefail

STORAGE_ACCOUNT="${STORAGE_ACCOUNT:-}"
CONTAINER="${CONTAINER:-}"
MI_CLIENT_ID="${MI_CLIENT_ID:-}"
LOG_FILE="${LOG_FILE:-$HOME/azure_backup.log}"
BACKUP_TMP="${BACKUP_TMP:-${TMPDIR:-/var/tmp}}"

TEMP_DIR=""

log() {
    echo "[$(date -u '+%Y-%m-%d %H:%M:%S UTC')] $*" | tee -a "$LOG_FILE"
}

die() {
    log "ERROR: $*" >&2
    exit 1
}

on_exit() {
    local code=$?
    if [[ -n "$TEMP_DIR" && -d "$TEMP_DIR" ]]; then
        rm -rf -- "$TEMP_DIR"
    fi
    if (( code != 0 )); then
        log "BACKUP FAILED (exit code: $code)" || true
    fi
}

trap on_exit EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# --- Validate arguments -----------------------------------------------------

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <source_directory>" >&2
    exit 1
fi

[[ -d "$1" ]] || die "Source directory does not exist: $1"

SOURCE_DIR=$(cd -- "$1" && pwd -P)

[[ "$SOURCE_DIR" != "/" ]] || die "Backing up the root directory is not supported."
[[ -r "$SOURCE_DIR" && -x "$SOURCE_DIR" ]] || die "Cannot read source directory."

# The log must not live inside the directory being archived.
case "$LOG_FILE" in
    "$SOURCE_DIR"/*) die "LOG_FILE is inside the source directory; set LOG_FILE elsewhere." ;;
esac

# --- Validate Azure settings ------------------------------------------------

[[ -n "$STORAGE_ACCOUNT" && -n "$CONTAINER" ]] || die "Set STORAGE_ACCOUNT and CONTAINER."

[[ "$STORAGE_ACCOUNT" =~ ^[a-z0-9]{3,24}$ ]] || die "Invalid storage account name."

if [[ ! "$CONTAINER" =~ ^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$ || "$CONTAINER" == *--* ]]; then
    die "Invalid container name."
fi

for cmd in tar gzip azcopy mktemp tee; do
    command -v "$cmd" >/dev/null 2>&1 || die "Required command not found: $cmd"
done

# --- Build names ------------------------------------------------------------

SAFE_NAME=$(basename -- "$SOURCE_DIR" | tr -c 'A-Za-z0-9._-' '_')
BACKUP_NAME="${SAFE_NAME}_$(date -u '+%Y%m%d_%H%M%S').tar.gz"
BLOB_URL="https://${STORAGE_ACCOUNT}.blob.core.windows.net/${CONTAINER}/${BACKUP_NAME}"

TEMP_DIR=$(mktemp -d -p "$BACKUP_TMP")
BACKUP_FILE="$TEMP_DIR/$BACKUP_NAME"

# --- Create archive ---------------------------------------------------------

log "Starting backup of $SOURCE_DIR to $STORAGE_ACCOUNT/$CONTAINER"

tar -czf "$BACKUP_FILE" -C "$(dirname -- "$SOURCE_DIR")" -- "$(basename -- "$SOURCE_DIR")"

# Confirm the archive can be read back before uploading it.
tar -tzf "$BACKUP_FILE" >/dev/null

BACKUP_SIZE=$(ls -lh -- "$BACKUP_FILE" | awk '{print $5}')
log "Archive created: $BACKUP_NAME ($BACKUP_SIZE)"

# --- Authenticate and upload ------------------------------------------------

login_args=(login --identity)
if [[ -n "$MI_CLIENT_ID" ]]; then
    login_args+=(--identity-client-id "$MI_CLIENT_ID")
fi

log "Signing in with managed identity..."
azcopy "${login_args[@]}" >/dev/null || die "Managed identity login failed."

log "Uploading to Azure Blob Storage..."
azcopy copy "$BACKUP_FILE" "$BLOB_URL" --overwrite=false --put-md5

log "BACKUP SUCCESSFUL: $BLOB_URL"