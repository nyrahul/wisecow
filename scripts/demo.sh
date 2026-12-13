#!/usr/bin/env bash
# Deploy the locally built image into an explicitly named Kind cluster.
set -euo pipefail
cd "$(dirname "$0")/.."
image=${1:-wisecow:test}
cluster=wisecow
kube() { kubectl --context "kind-$cluster" "$@"; }

kind load docker-image "$image" --name "$cluster"
tmp=$(mktemp -d)
trap 'if [[ -n ${forward:-} ]]; then kill "$forward" || true; fi; rm -rf "$tmp"' EXIT
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost \
    -addext subjectAltName=DNS:localhost -keyout "$tmp/key" -out "$tmp/cert"
kube create secret tls wisecow-tls --cert="$tmp/cert" --key="$tmp/key" \
    --dry-run=client -o yaml | kube apply -f -
cp -r k8s "$tmp/"
sed -i "s|image: wisecow:test|image: $image|" "$tmp/k8s/deployment.yaml"
kube apply -k "$tmp/k8s"
kube rollout restart deployment/wisecow
kube rollout status deployment/wisecow --timeout=180s
kube get pods,svc
kube port-forward service/wisecow 8443:443 &
forward=$!
curl --retry 10 --retry-connrefused --retry-delay 1 --max-time 5 -fsS \
    --cacert "$tmp/cert" https://localhost:8443/ | tee "$tmp/body"
grep -Fq '^__^' "$tmp/body"
python3 scripts/health.py https://localhost:8443/ --ca "$tmp/cert"
