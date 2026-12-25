#!/usr/bin/env bash

set -o pipefail

SRVPORT="${SRVPORT:-4499}"
RSPDIR="$(mktemp -d "${TMPDIR:-/tmp}/wisecow.XXXXXX")"
RSPFILE="$RSPDIR/response"
mkfifo "$RSPFILE"
trap 'rm -f "$RSPFILE"; rmdir "$RSPDIR"' EXIT

handle_request() {
	local method path version body status
	read -r method path version || return

	if [[ "$method" == "GET" && "$path" == "/healthz" ]]; then
		body="ok"
	else
		body="$(fortune | cowsay | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')"
	fi

	status="200 OK"
	printf 'HTTP/1.1 %s\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: %s\r\nConnection: close\r\n\r\n%s' \
		"$status" "$(printf '%s' "$body" | wc -c | tr -d ' ')" "$body" > "$RSPFILE"
}

prerequisites() {
	local command_name
	for command_name in cowsay fortune nc mkfifo; do
		if ! command -v "$command_name" >/dev/null 2>&1; then
			printf 'Missing prerequisite: %s\n' "$command_name" >&2
			exit 1
		fi
	done
}

main() {
	prerequisites
	echo "Wisdom served on port=$SRVPORT..."

	while true; do
		cat "$RSPFILE" | nc -lN "$SRVPORT" | handle_request
		sleep 0.1
	done
}

main
