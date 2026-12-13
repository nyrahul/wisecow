#!/usr/bin/env bash
set -eu

# Each connection gets its own handler, including concurrent Kubernetes probes.
if [[ ${1:-} != respond ]]; then
    exec socat TCP-LISTEN:4499,reuseaddr,fork,max-children=16 EXEC:"bash $0 respond"
fi

while IFS= read -r -t 5 line; do
    if [[ -z "$line" || "$line" == $'\r' ]]; then
        printf 'HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\n\r\n<pre>'
        fortune | cowsay | sed 's/\&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'
        printf '</pre>\n'
        exit 0
    fi
done
