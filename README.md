# Hyped Journey — End-to-End DevSecOps & GitOps Implementation

<div align="center">

![DevSecOps + GitOps Pipeline](diagrams/DevSecOps+GitOps.gif)

[![Jenkins](https://img.shields.io/badge/Jenkins-CI%2FCD-D24939?logo=jenkins&logoColor=white)](https://jenkins.io)
[![ArgoCD](https://img.shields.io/badge/ArgoCD-GitOps-EF7B4D?logo=argo&logoColor=white)](https://argoproj.github.io/cd/)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-EKS-326CE5?logo=kubernetes&logoColor=white)](https://kubernetes.io)
[![Terraform](https://img.shields.io/badge/Terraform-IaC-7B42BC?logo=terraform&logoColor=white)](https://terraform.io)
[![AWS](https://img.shields.io/badge/AWS-Cloud-FF9900?logo=amazonaws&logoColor=white)](https://aws.amazon.com)
[![Docker](https://img.shields.io/badge/Docker-Hub-2496ED?logo=docker&logoColor=white)](https://hub.docker.com)
[![SonarQube](https://img.shields.io/badge/SonarQube-Quality%20Gate-4E9BCD?logo=sonarqube&logoColor=white)](https://sonarqube.org)
[![Trivy](https://img.shields.io/badge/Trivy-Security%20Scan-1904DA?logo=aqua&logoColor=white)](https://trivy.dev)
[![OWASP](https://img.shields.io/badge/OWASP-Dependency%20Check-000000?logo=owasp&logoColor=white)](https://owasp.org)
[![Prometheus](https://img.shields.io/badge/Prometheus-Monitoring-E6522C?logo=prometheus&logoColor=white)](https://prometheus.io)
[![Grafana](https://img.shields.io/badge/Grafana-Dashboards-F46800?logo=grafana&logoColor=white)](https://grafana.com)

**A production-grade DevSecOps pipeline built around a full-stack travel planning platform — CI/CD automation, Infrastructure as Code, GitOps, container security scanning, and Kubernetes orchestration on AWS EKS.**

</div>

---

## Overview

| Capability | Implementation |
|---|---|
| CI/CD Automation | Jenkins (Shared Library) with parameterized pipelines |
| Security Scanning | Trivy · OWASP Dependency Check · SonarQube Quality Gates |
| Containerization | Multi-stage Docker builds pushed to Docker Hub |
| Infrastructure as Code | Terraform — AWS EKS, VPC, EC2, NLB, EBS |
| GitOps Delivery | ArgoCD with auto-sync, self-heal, and prune |
| Container Orchestration | Kubernetes — Deployments, StatefulSet, Jobs, Ingress |
| Persistent Storage | AWS EBS (gp2) dynamic provisioning via StorageClass |
| Monitoring | Prometheus + Grafana (kube-prometheus-stack) |
| Email Notifications | Build success/failure alerts via Jenkins Email Extension |

---

## Architecture

### Infrastructure Overview

![Infrastructure Diagram](diagrams/infra.png)

### System Architecture

```
┌─────────────────────────────────────────────────────────────────────────┐
│                            AWS EKS CLUSTER                               │
│                                                                           │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │              AWS Network Load Balancer (NLB)                     │   │
│   │                  NGINX Ingress Controller                        │   │
│   └──────────────────────────┬──────────────────────────────────────┘   │
│                               │                                           │
│              ┌────────────────┴────────────────┐                         │
│              │                                 │                         │
│   ┌──────────▼──────────┐         ┌────────────▼────────────┐           │
│   │  Frontend (Next.js) │◄────────│  Worker (Puppeteer)     │           │
│   │  Deployment ×2      │  BullMQ │  Deployment ×2          │           │
│   └──────────┬──────────┘  Queue  └────────────┬────────────┘           │
│              │                                 │                         │
│              └────────────────┬────────────────┘                         │
│                               │                                           │
│              ┌────────────────┴────────────────┐                         │
│              │                                 │                         │
│   ┌──────────▼──────────┐         ┌────────────▼────────────┐           │
│   │  PostgreSQL 14      │         │  Redis 6                │           │
│   │  StatefulSet ×1     │         │  Deployment ×1          │           │
│   │  EBS 10Gi (gp2)     │         │  In-Memory Queue        │           │
│   └─────────────────────┘         └─────────────────────────┘           │
│                                                                           │
│   ┌─────────────────────────────────────────────────────────────────┐   │
│   │  Monitoring Stack (kube-prometheus-stack)                        │   │
│   │  Prometheus  ·  Grafana  ·  AlertManager                        │   │
│   └─────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                         CI/CD INFRASTRUCTURE (EC2)                       │
│   Jenkins Master  ──►  SonarQube  ──►  Docker Hub  ──►  GitHub          │
└─────────────────────────────────────────────────────────────────────────┘
```

---

## Infrastructure as Code — Terraform

The entire AWS infrastructure is provisioned with Terraform from the `Terra/` directory. No resources were created manually through the console.

**What Terraform provisions:**

| Resource | Details |
|---|---|
| VPC | Custom CIDR `10.0.0.0/16`, public + private subnets across AZs, NAT Gateway, IGW |
| EKS Cluster | Kubernetes 1.32, EKS Auto Mode with `general-purpose` node pool |
| EC2 Instance | `t2.large` Jenkins Master, 30GB gp3, public subnet, bootstrapped via `userdata.sh` |
| AWS Load Balancer Controller | Helm-deployed via `eks-blueprints-addons`, IRSA-enabled |
| NGINX Ingress Controller | Internet-facing NLB, `nlb` type, health checks on `/healthz` |
| Cert-Manager | Helm-deployed for TLS certificate management |
| kube-prometheus-stack | Prometheus + Grafana + AlertManager, `monitoring` namespace |
| ArgoCD | Helm-deployed (`argo-cd` chart v5.51.6), projects and apps applied via `kubectl_manifest` |
| EBS Storage | EKS Auto Mode built-in provisioner (`ebs.csi.eks.amazonaws.com`) — no standalone addon needed |

**Terraform module structure:**

```
Terra/
├── main.tf          # VPC, EKS cluster, EC2 Jenkins instance
├── addons.tf        # ALB controller, NGINX ingress, cert-manager, Prometheus stack
├── argocd.tf        # ArgoCD Helm release + project/app manifests via kubectl_manifest
├── security.tf      # Security groups
├── locals.tf        # Computed values, subnet CIDRs, tags
├── variable.tf      # Input variables (region, cluster name, k8s version, etc.)
├── outputs.tf       # Cluster endpoint, kubeconfig command, ArgoCD access commands
└── versions.tf      # Provider version constraints
```

---

## DevSecOps Pipeline

### Full Pipeline Flow

```
Developer  ──►  git push
                    │
                    ▼
        ┌───────────────────────────────────────────┐
        │           JENKINS CI PIPELINE             │
        │                                           │
        │  1. Validate Parameters                   │
        │  2. Workspace Cleanup                     │
        │  3. Git Checkout (main)                   │
        │  4. Trivy Filesystem Scan          ──► ⚠️  │
        │  5. OWASP Dependency Check         ──► ⚠️  │
        │  6. SonarQube Code Analysis        ──► ⚠️  │
        │  7. SonarQube Quality Gate (pass/fail)    │
        │  8. Docker Build  (frontend + worker)     │
        │  9. Docker Push → Docker Hub              │
        │  10. Trigger CD Pipeline ──────────────── │
        └───────────────────────────────────────────┘
                    │
                    ▼
        ┌───────────────────────────────────────────┐
        │           JENKINS CD PIPELINE             │
        │                                           │
        │  1. Workspace Cleanup                     │
        │  2. Git Checkout                          │
        │  3. Verify Docker Image Tags              │
        │  4. Update K8s Manifests (sed image tags) │
        │  5. Git Commit & Push → GitHub            │
        │  6. Email Notification (success/failure)  │
        └───────────────────────────────────────────┘
                    │
                    ▼
        ┌───────────────────────────────────────────┐
        │           ARGOCD GITOPS                   │
        │                                           │
        │  1. Detect Git Repository Changes         │
        │  2. Diff Desired vs Live State            │
        │  3. Auto-Sync Kubernetes Manifests        │
        │  4. Apply Resources to EKS Cluster        │
        │  5. Health Check All Resources            │
        │  6. Self-Heal on Configuration Drift      │
        │  7. Prune Orphaned Resources              │
        └───────────────────────────────────────────┘
                    │
                    ▼
             AWS EKS — Production
```

### CI Pipeline — Successful Run

![CI Pipeline Success](SS/CI-pipeline-success.png)

The CI pipeline uses a **Jenkins Shared Library** (`@Library('Shared')`) so all stage logic is reusable across projects. Key stages:

```groovy
stage("Trivy: Filesystem scan")        // Scans repo for CVEs before any build
stage("OWASP: Dependency check")       // Checks all npm dependencies against NVD
stage("SonarQube: Code Analysis")      // Static analysis — bugs, smells, hotspots
stage("SonarQube: Code Quality Gates") // Pipeline fails if quality gate not passed
stage("Docker: Build Images")          // Builds frontend + worker from repo root
stage("Docker: Push to DockerHub")     // Tags and pushes with build-time version tag
```

On success, CI automatically triggers the CD pipeline passing the image tags as parameters.

### CD Pipeline — Successful Run

![CD Pipeline Success](SS/CD-pipeline-success.png)

```groovy
stage("Update: Kubernetes manifests")  // sed replaces image tags in deployment.yml
stage("Git: Code update and push")     // Commits updated manifest back to GitHub
```

ArgoCD watches the repo and auto-syncs the moment the manifest changes — completing the GitOps loop.

### Email Notification on Deployment

![Pipeline Success Email](SS/pipeline-success-mail.png)

The CD pipeline sends an HTML email on every build with the job name, build number, and a direct link to the build URL — both on success and failure.

---

## Security Implementation

Three independent security tools run in the CI pipeline before any image is built or pushed.

### SonarQube — Code Quality & Security Gate

![SonarQube Quality Gate](SS/sonarqube-quality.png)

- Static analysis for bugs, code smells, and security hotspots
- Quality Gate enforced — pipeline **fails and stops** if the gate is not passed
- Project key: `hyped-journey`

### Trivy — Filesystem Vulnerability Scan
Scans the entire repository filesystem for known CVEs in OS packages and application dependencies. Results are archived as XML artifacts in Jenkins.

### OWASP Dependency Check
Queries the National Vulnerability Database (NVD) against every npm dependency. Catches vulnerable transitive dependencies. Results archived alongside Trivy reports.

All three tools run **before** Docker build — a vulnerable or low-quality build never reaches the registry.

---

## GitOps with ArgoCD

![ArgoCD Dashboard](SS/ArgoCd.png)

ArgoCD manages the live cluster state by continuously reconciling it against the Git repository.

**ArgoCD Application config (`argocd/applications/hyped-journey-app.yml`):**

```yaml
syncPolicy:
  automated:
    prune: true       # Removes resources deleted from Git
    selfHeal: true    # Reverts manual changes made directly to the cluster
  syncOptions:
    - CreateNamespace=true
```

**ArgoCD Project config (`argocd/projects/hyped-journey-project.yaml`):**
- Scoped to a single source repo and destination namespace (`trip-planner`)
- Explicit whitelist of allowed Kubernetes resource types (RBAC, StorageClass, Ingress, HPA, PDB, etc.)
- Cluster-level resources (Namespace, ClusterRole, ClusterIssuer) explicitly permitted

The CD pipeline updates the image tag in `k8s/deployment.yml` and pushes to GitHub. ArgoCD detects the diff and rolls out the new version — no `kubectl apply` ever runs manually in production.

---

## Monitoring & Observability

### Grafana Dashboard

![Grafana Dashboard](SS/Grafana_Dash.png)

### Prometheus

![Prometheus](SS/Prometheus.png)

The cluster runs the **kube-prometheus-stack** provisioned by Terraform (`enable_monitoring = true`):

- Prometheus scrapes metrics from all pods and Kubernetes system components
- Grafana provides pre-built dashboards for cluster health, pod resource usage, and ingress traffic
- AlertManager handles alert routing

Application-level health is enforced via Kubernetes probes on all deployments:

```yaml
livenessProbe:
  httpGet: { path: /, port: 3000 }
  initialDelaySeconds: 120
  periodSeconds: 10

readinessProbe:
  httpGet: { path: /, port: 3000 }
  initialDelaySeconds: 30
  periodSeconds: 10
```

---

## Application

![Hyped Journey App](SS/hyped-journey1.png)

---

## Kubernetes Resources

All resources live in the `trip-planner` namespace, provisioned by a single `k8s/deployment.yml` manifest.

| Resource | Kind | Replicas | Notes |
|---|---|---|---|
| `frontend` | Deployment | 2 | Next.js 14, liveness + readiness probes |
| `worker` | Deployment | 2 | Puppeteer scraping worker via BullMQ |
| `postgres` | StatefulSet | 1 | PostgreSQL 14, 10Gi EBS PVC |
| `redis` | Deployment | 1 | Redis 6 Alpine, in-memory queue |
| `prisma-migrate` | Job | — | Runs `prisma db push` on deploy, TTL 100s |
| `trip-planner-ingress` | Ingress | — | NGINX, CORS enabled, routes to frontend:3000 |

### Init Container Ordering

Both `frontend` and `worker` pods use init containers to enforce startup order:

```
wait-for-postgres  →  wait-for-redis  →  wait-for-migration  →  app container
```

### Resource Limits

```yaml
# Frontend & Worker
requests:  { memory: "512Mi", cpu: "250m" }
limits:    { memory: "1Gi",   cpu: "500m" }

# Redis
requests:  { memory: "128Mi", cpu: "100m" }
limits:    { memory: "256Mi", cpu: "200m" }
```

### Storage

```yaml
# EBS StorageClass — EKS Auto Mode built-in provisioner
provisioner: ebs.csi.eks.amazonaws.com
volumeBindingMode: WaitForFirstConsumer

# PostgreSQL PVC
storageClassName: ebs-gp2
storage: 10Gi
accessModes: [ReadWriteOnce]
```

### Secrets Management

Sensitive values (JWT key, Stripe keys, Bright Data credentials, Google AI key) are stored as Kubernetes Secrets and injected as environment variables — never hardcoded in application code or committed as plaintext.

---

## Application Stack

### Frontend — `umar272003/trip-planner-frontend`

| Layer | Technology |
|---|---|
| Framework | Next.js 14 (App Router) |
| Language | TypeScript |
| Styling | TailwindCSS + NextUI + Framer Motion |
| State | Zustand |
| Database ORM | Prisma 5 → PostgreSQL 14 |
| Queue Client | BullMQ + ioredis |
| Payments | Stripe |
| AI | Google Generative AI (Gemini) |

### Worker — `umar272003/trip-planner-worker`

| Layer | Technology |
|---|---|
| Runtime | Node.js 18 + TypeScript |
| Queue Consumer | BullMQ |
| Scraping Engine | Puppeteer + Bright Data Scraping Browser |
| Database ORM | Prisma 5 → PostgreSQL 14 |

The worker consumes jobs from the BullMQ Redis queue and runs Puppeteer-based scrapers for flights, hotels, packages, and locations via Bright Data's remote browser infrastructure.

### Dockerfile Pattern

Both images are built from the **repository root** so the shared `prisma/` schema is available in the build context for `prisma generate`:

```dockerfile
FROM node:18-bookworm-slim
COPY prisma ./prisma          # shared schema
COPY frontend/package*.json ./
RUN npm ci
COPY frontend/ .
RUN npx prisma generate
RUN npm run build
```

---

## Project Structure

```
.
├── argocd/
│   ├── applications/
│   │   └── hyped-journey-app.yml          # ArgoCD Application (auto-sync, self-heal)
│   └── projects/
│       └── hyped-journey-project.yaml     # ArgoCD Project (RBAC, resource whitelist)
│
├── diagrams/
│   ├── DevSecOps+GitOps.gif               # Full pipeline animation
│   └── infra.png                          # AWS infrastructure diagram
│
├── SS/
│   ├── CI-pipeline-success.png            # Jenkins CI all stages green
│   ├── CD-pipeline-success.png            # Jenkins CD all stages green
│   ├── pipeline-success-mail.png          # HTML email notification
│   ├── sonarqube-quality.png              # SonarQube quality gate passed
│   ├── ArgoCd.png                         # ArgoCD synced application
│   ├── Grafana_Dash.png                   # Grafana cluster dashboard
│   ├── Prometheus.png                     # Prometheus metrics
│   └── hyped-journey1.png                 # Live application
│
├── Terra/
│   ├── main.tf                            # VPC, EKS cluster, EC2 Jenkins instance
│   ├── addons.tf                          # ALB controller, NGINX, cert-manager, Prometheus
│   ├── argocd.tf                          # ArgoCD Helm + project/app manifests
│   ├── security.tf                        # Security groups
│   ├── variable.tf                        # Input variables
│   ├── outputs.tf                         # Cluster endpoint, access commands
│   └── versions.tf                        # Provider constraints
│
└── Source-Code/
    ├── Jenkinsfile                        # CI pipeline (Trivy → OWASP → Sonar → Docker)
    ├── GitOps/
    │   └── Jenkinsfile                    # CD pipeline (manifest update → git push)
    ├── k8s/
    │   ├── deployment.yml                 # All Kubernetes resources (single manifest)
    │   └── ebs-storageclass.yaml          # AWS EBS dynamic provisioner
    ├── frontend/
    │   ├── Dockerfile                     # Next.js container image
    │   └── src/                           # Next.js 14 App Router source
    ├── backend/
    │   ├── Dockerfile                     # Worker container image
    │   ├── worker.ts                      # BullMQ worker entrypoint
    │   └── src/scraping/                  # Puppeteer scrapers (flights, hotels, packages)
    ├── prisma/
    │   └── schema.prisma                  # Shared DB schema (used by both images)
    ├── db_backup/                         # PostgreSQL backup dumps
    └── deploy.sh                          # Manual deployment script with health checks
```

---

## Technology Summary

**CI/CD:** Jenkins · Jenkins Shared Library · Docker Hub  
**Security:** Trivy · OWASP Dependency Check · SonarQube  
**GitOps:** ArgoCD · GitHub  
**IaC:** Terraform · AWS EKS Blueprints · Helm  
**Cloud:** AWS EKS (Auto Mode) · AWS EBS · AWS NLB · AWS VPC · EC2  
**Kubernetes:** Deployment · StatefulSet · Job · Ingress · ConfigMap · Secret · PVC · StorageClass  
**Application:** Next.js 14 · Node.js 18 · TypeScript · PostgreSQL 14 · Redis 6 · Prisma · BullMQ · Puppeteer  
**Monitoring:** Prometheus · Grafana · AlertManager  
**Notifications:** Jenkins Email Extension (HTML build reports)

---

<div align="center">

Built by [Umar Shaikh](https://github.com/umar-sk-07)

</div>
