# Wisecow on Kubernetes

This AccuKnox trainee assessment builds on [nyrahul/wisecow](https://github.com/nyrahul/wisecow).
The Bash app pipes a random fortune into cowsay. The original shared FIFO
handled one connection at a time. Here socat gives each connection its own
handler so a readiness probe and a browser request can run concurrently.

## Run the assessment on GitHub

1. Open **Actions** in the fork and enable workflows if GitHub prompts you.
2. Push a commit or select **Build, publish and deploy Wisecow → Run workflow** on main.
3. Check the run for the pushed image digest, two ready pods, the Service,
   the ASCII cow and an UP result over HTTPS. Save the run link for review.

Every push builds a non-root Docker image and publishes it to
`ghcr.io/sheersh123/wisecow:<commit-sha>` using the built-in GitHub token.
The repository must allow Actions to write packages. The workflow creates a
temporary Kind cluster on the runner and loads the same image directly into
its nodes after publication. This works even when the package is private.
No cloud account, registry password or stored kubeconfig is needed.

The cluster disappears with the runner. This demonstrates automated deployment
and verification on each build. It does not provide a permanent public URL.

## Test locally

For just the application, use Docker and visit http://localhost:4499.

```sh
docker build -t wisecow:test .
docker run --rm -p 127.0.0.1:4499:4499 wisecow:test
```

For the Kubernetes demo, install Docker, Kind, kubectl, OpenSSL, curl and
Python 3 on Linux. Run from the project root with port 8443 available.

```sh
docker build -t wisecow:test .
kind create cluster --name wisecow
bash scripts/demo.sh
```

The demo uses the kind-wisecow context and default namespace. It creates
a one-day self-signed certificate for localhost and stores the key in a
Kubernetes TLS Secret. Kustomize creates the proxy ConfigMap, Deployment
and ClusterIP Service. Each pod runs Caddy and Wisecow as non-root containers.
The Service exposes only HTTPS on 443. Caddy terminates TLS on 8443 and
forwards HTTP to Wisecow on the pod's loopback interface at port 4499.
The test trusts the generated certificate explicitly and checks the cow
and HTTP status. The script closes the port forward on exit.

To inspect the local deployment again, run these in separate terminals.

```sh
kubectl --context kind-wisecow port-forward svc/wisecow 8443:443
```

```sh
kubectl --context kind-wisecow get secret wisecow-tls -o jsonpath='{.data.tls\.crt}' | base64 -d > localhost.crt
curl --cacert localhost.crt https://localhost:8443/
```

Clean up with `kind delete cluster --name wisecow`. For a lasting deployment,
use a dedicated cluster, a pullable image, a public endpoint and a renewable
certificate for its DNS name. Keep private keys out of Git.

## Python utilities (Problem 2)

Both scripts use only the Python 3 standard library.

**Objective 3 – Log analyzer**

```sh
python3 scripts/logs.py scripts/sample.log
```

Reads Apache or Nginx common/combined logs line by line, counts 404 responses,
reports skipped lines and ranks the ten busiest paths and clients. Query
strings are excluded. The sample has three requests, one 404 and two hits on /.

**Objective 4 – Application health**

```sh
python3 scripts/health.py http://localhost:4499
python3 scripts/health.py https://localhost:8443 --ca localhost.crt --timeout 5
```

Run against the matching server above. The checker follows redirects.
A final 2xx returns UP (exit 0). Other statuses, timeouts, certificate
errors and connection failures return DOWN (exit 1). Schedule repeated
checks with cron if desired.
