# Wisecow

Wisecow serves a random `fortune` message formatted by `cowsay` over HTTP on port
4499. `GET /healthz` returns `ok` for Kubernetes health probes.

## Run locally

Install Bash, `fortune-mod`, `cowsay`, and netcat (`netcat-openbsd` on Debian or
Ubuntu), then run:

```bash
./wisecow.sh
```

Open `http://localhost:4499`. Set `SRVPORT` to change the listening port.

## Build and run the container

```bash
docker build -t wisecow:local .
docker run --rm -p 4499:4499 wisecow:local
```

The image runs as a non-root user. The Kubernetes deployment keeps its root
filesystem read-only and mounts a temporary in-memory directory for the
server's FIFO.

## Kubernetes and TLS

The manifests in `k8s/` define a two-replica Deployment, a ClusterIP Service,
and an NGINX Ingress. The Ingress terminates TLS; traffic from the ingress to
the service remains HTTP inside the cluster.

1. Build and publish the image, then replace the placeholder image in
   `k8s/deployment.yaml` with your GHCR image.
2. Ensure an NGINX Ingress controller is installed and DNS for your hostname
   points to its external address.
3. Replace `wisecow.example.com` in `k8s/ingress.yaml` with your hostname and
   create the TLS secret in the deployment namespace:

   ```bash
   kubectl create secret tls wisecow-tls \
     --cert=path/to/tls.crt --key=path/to/tls.key
   kubectl apply -f k8s/
   ```

The certificate and private key belong in the Kubernetes secret, not in this
repository. For a private GHCR package, configure an `imagePullSecret` for the
cluster as well; a public package can be pulled without one.

## GitHub Actions

`.github/workflows/build-deploy.yml` builds on pull requests and pushes. Pushes
to `main` publish commit-SHA and `latest` tags to GHCR. To enable automatic
deployment, add a repository Actions secret named `KUBE_CONFIG_BASE64`
containing the base64-encoded kubeconfig for a deployment-only Kubernetes
identity. The workflow applies the Deployment and Service, updates the image
to the just-built commit, and waits for rollout. If the secret is absent, image
publishing still runs and deployment is skipped.

Make the GitHub repository public in its repository settings as required. GHCR
package visibility is managed separately; set it to public if your cluster
should pull the image without registry credentials.

## Additional Bash/Python objectives

Two optional operations scripts are included:

- `scripts/system_health.sh` samples CPU, memory, disk, and process count.
  Defaults alert above 80% CPU, 80% memory, 80% disk, or 300 processes; set
  `CPU_THRESHOLD`, `MEMORY_THRESHOLD`, `DISK_THRESHOLD`, `PROCESS_THRESHOLD`,
  or `MONITOR_PATH` to customize them. It exits with status 1 if any limit is
  exceeded. Run it on Linux with `bash scripts/system_health.sh`.
- `scripts/analyze_web_logs.py` summarizes 404 responses, most requested paths,
  and busiest client IPs from Apache/Nginx combined access logs:

  ```bash
  python3 scripts/analyze_web_logs.py /var/log/nginx/access.log --top 10
  ```
