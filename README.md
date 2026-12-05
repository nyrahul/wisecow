# Wisecow — Containerized Kubernetes Deployment with Automated CI/CD & AWS HTTPS

**Live Application (HTTPS):** https://wisecow.altamash.cloud

Containerization, Kubernetes deployment on a Kind cluster (AWS EC2), automated GitHub Actions CI/CD with GitOps image SHA updates, and end-to-end SSL/TLS termination using **AWS Certificate Manager (ACM)**, **Application Load Balancer (ALB)**, and **Route 53**.

---

## Architecture Overview

```mermaid
flowchart LR
    User["User / Browser<br/>https://wisecow.altamash.cloud"] -->|1. DNS Lookup| R53["AWS Route 53<br/>Alias A Record"]
    User -->|2. HTTPS :443 Encrypted| ALB["AWS Application Load Balancer<br/>SSL/TLS Termination (:443)<br/>HTTP :80 → 301 HTTPS"]
    ACM["AWS Certificate Manager (ACM)<br/>CN=wisecow.altamash.cloud"] -->|SSL Cert| ALB
    ALB -->|3. Decrypted HTTP :80| Ing["NGINX Ingress Controller<br/>(EC2 Kind Cluster)"]
    Ing -->|4. Route /| Svc["Service: wisecow<br/>ClusterIP :80 → :4499"]
    Svc --> Pod1["Wisecow Pod 1<br/>:4499 (UID 10001)"]
    Svc --> Pod2["Wisecow Pod 2<br/>:4499 (UID 10001)"]

    GH["GitHub Repo (main)"] -->|Push| CI["1. CI Build & Test (:4499)"]
    CI -->|Push :sha| DH["Docker Hub<br/>altamsh/wisecow"]
    CI --> Upd["2. yq Update Manifest<br/>k8s/deployment.yaml"]
    Upd -->|Commit skip ci| GH
    Upd --> CD["3. CD SSH → EC2<br/>git pull + kubectl apply"]
    CD -->|Rollout| Ing
    DH -.->|Pull :sha image| Pod1
```

---

## Tech Stack & Components

- **Application**: `wisecow.sh` (serves `fortune` + `cowsay` over HTTP on port `4499`)
- **Containerization**: `Dockerfile` based on `ubuntu:22.04` with `fortune-mod`, `fortunes-min`, `cowsay`, `netcat-openbsd`, and non-root user (`UID 10001`)
- **Kubernetes (Kind on EC2)**:
  - `k8s/namespace.yaml` — Dedicated `wisecow` namespace
  - `k8s/deployment.yaml` — 2 replicas, non-root `securityContext` (`runAsUser: 10001`), resource requests/limits, readiness & liveness probes
  - `k8s/service.yaml` — `ClusterIP` service exposing port `80` → container port `4499`
  - `k8s/ingress.yaml` — `nginx` Ingress routing traffic to the `wisecow` service
  - `k8s/tls-cert.yaml` — `cert-manager` `Issuer` & `Certificate` manifest for cluster-level TLS (`wisecow-tls`)
- **CI/CD**: `.github/workflows/ci-cd.yml` (GitHub Actions)
- **AWS Networking & SSL**:
  - **AWS Certificate Manager (ACM)** — Trusted public SSL/TLS certificate for `wisecow.altamash.cloud`
  - **AWS Application Load Balancer (ALB)** — Terminates HTTPS (`443`) using ACM and forwards traffic to EC2 (`80`)
  - **AWS Route 53** — Alias `A` record mapping `wisecow.altamash.cloud` to the ALB

---

## Repository Structure

```text
.
├── .github/
│   └── workflows/
│       └── ci-cd.yml       # Build, test, push, auto-update image SHA, and deploy to EC2 Kind
├── k8s/
│   ├── namespace.yaml      # wisecow namespace
│   ├── deployment.yaml     # Auto-updated with :sha-<commit> image tag by CI
│   ├── service.yaml        # ClusterIP service (80 -> 4499)
│   ├── ingress.yaml        # NGINX Ingress rules
│   └── tls-cert.yaml       # cert-manager Issuer & Certificate
├── screenshots/            # Ordered, redacted verification screenshots
├── Dockerfile              # Non-root Wisecow container image
├── wisecow.sh              # Wisecow shell web server
└── README.md
```

---

## CI/CD Pipeline Workflow

Triggered automatically on every push to `main` (and manually via `workflow_dispatch`):

1. **CI (`ci` job)**:
   - Builds the Docker image using Docker Buildx with GitHub Actions cache.
   - Runs a smoke test container on port `4499` and verifies `<pre>` cow wisdom HTML output.
   - Logs in to Docker Hub and pushes two tags:
     - `docker.io/<DOCKERHUB_USERNAME>/wisecow:latest`
     - `docker.io/<DOCKERHUB_USERNAME>/wisecow:sha-<commit_sha>`

2. **Auto-Update Manifest (`update-manifest` job)**:
   - Uses `yq` to update the container image in `k8s/deployment.yaml` to the exact commit SHA tag (`:sha-<commit_sha>`).
   - Commits and pushes the updated manifest back to `main` as `github-actions[bot]` with `[skip ci]`.

3. **Continuous Deployment (`deploy` job)**:
   - Connects to the EC2 instance over SSH.
   - Pulls the latest `main` branch (`git fetch origin main && git reset --hard origin/main`).
   - Applies all manifests in `k8s/` to the Kind cluster.
   - Waits for `deployment/wisecow` rollout completion so pods run with the newly pushed image and manifests.

### GitHub Actions Configuration

Configure these in **GitHub Repository → Settings → Secrets and variables → Actions**:

| Type | Name | Description |
| :--- | :--- | :--- |
| Variable | `DOCKERHUB_USERNAME` | Docker Hub username |
| Secret | `DOCKERHUB_TOKEN` | Docker Hub access token |
| Secret | `EC2_HOST` | Public IP or hostname of the EC2 instance |
| Secret | `EC2_USER` | SSH username on EC2 (e.g. `ubuntu`) |
| Secret | `EC2_SSH_KEY` | Private SSH key (`.pem`) for EC2 access |

---

## EC2, Kind & AWS Setup Summary

1. **EC2 & Kind Cluster**:
   - Kind cluster created on EC2 with host port mappings (`80` and `443`) and `ingress-ready=true` node label.
   - Kind `ingress-nginx` controller and `cert-manager` installed on the cluster.
2. **AWS ACM, ALB & Route 53**:
   - Public SSL certificate issued in **AWS Certificate Manager (ACM)** for `wisecow.altamash.cloud` via DNS validation.
   - **Application Load Balancer** configured with `HTTPS :443` listener using the ACM certificate → forwarding to the EC2 Target Group (`HTTP :80`).
   - **Route 53** `A` record (Alias) pointing `wisecow.altamash.cloud` to the ALB DNS name.

---

## Deployment & Verification Evidence

### 1. CI/CD Auto-Updated Deployment & Rolling Update
`kubectl describe deployment wisecow -n wisecow` confirms `RollingUpdate`, `2 desired | 2 available`, and the CI-injected image `docker.io/altamsh/wisecow:sha-db805a7f0426608fafee47d7246ce860a1d753a7`.

![Deployment Rollout and SHA Image](screenshots/01-k8s-deployment-rollout.png)

### 2. Running Pods & ClusterIP Service
`kubectl get all -n wisecow` shows both `wisecow` pods `1/1 Running` (`0` restarts) behind the `wisecow` `ClusterIP` service on port `80`.

![Kubernetes Pods and Service](screenshots/02-k8s-pods-service.png)

### 3. NGINX Ingress & Full Namespace Overview
`kubectl get all,ingress -n wisecow` confirms `wisecow-ingress` (`nginx` IngressClass) is active and bound to ports `80, 443`.

![Kubernetes Resources and Ingress](screenshots/03-k8s-all-and-ingress.png)

### 4. Application Pod Logs
`kubectl logs -n wisecow deployment/wisecow --tail=10` verifies incoming `GET / HTTP/1.1` requests are handled cleanly by the Wisecow containers.

![Wisecow Pod Logs](screenshots/04-k8s-pod-logs.png)

### 5. In-Cluster `cert-manager` TLS Certificate
`kubectl get certificate,secret -n wisecow` shows `certificate.cert-manager.io/wisecow-tls` in `Ready: True` state with its `kubernetes.io/tls` secret provisioned inside the cluster.

![cert-manager TLS Certificate](screenshots/05-k8s-tls-certificate.png)

### 6. AWS Application Load Balancer (`wisecow-alb`) & Listeners
The Application Load Balancer terminates public HTTPS (`:443`) using the trusted **AWS Certificate Manager (ACM)** certificate (`ELBSecurityPolicy-TLS13-1-2-Res...`) and forwards traffic to the healthy `wisecow-TG` target group on EC2. *(Account identifiers redacted.)*

![AWS ALB Listeners](screenshots/06-aws-alb-listeners.png)

### 7. AWS Route 53 Alias `A` Record
Route 53 maps `wisecow.altamash.cloud` via an `A` (Alias) record directly to `dualstack.wisecow-alb-699214088.eu-north-1.elb.amazonaws.com.`.

![Route 53 Alias Record](screenshots/07-aws-route53-record.png)

### 8. DNS Resolution Verification
`nslookup wisecow.altamash.cloud` resolves to the ALB public IP addresses (`13.61.76.131`, `13.63.106.182`).

![DNS Resolution Output](screenshots/08-dns-nslookup.png)

### 9. Domain Reachability (HTTP)
`curl -i http://wisecow.altamash.cloud/` confirms domain routing reaches the Wisecow backend through the ALB and Ingress.

![HTTP Domain Verification](screenshots/09-http-domain-response.png)

### 10. Live HTTPS (`HTTP/2 200`) Verification
`curl -i https://wisecow.altamash.cloud` verifies end-to-end trusted HTTPS (`HTTP/2 200`) returning the Wisecow ASCII cow wisdom output.

![Live HTTPS Verification](screenshots/10-https-live-domain-verified.png)
