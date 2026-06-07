# 🔵🟢 Blue-Green Deployment — CI/CD with Docker & Kubernetes

> Zero-downtime deployments using a Blue-Green strategy, automated with Jenkins CI/CD, containerized with Docker, and orchestrated on Kubernetes.

---

## 📐 Architecture

```
GitHub (push) → Jenkins Pipeline → Docker Build → Push to Registry
                                                          ↓
                                              Deploy to Inactive Slot
                                                      (green)
                                                          ↓
                                               Smoke Tests + Approval
                                                          ↓
                                          kubectl patch svc → Switch Traffic
                                                          ↓
                                              Users → webapp-service → GREEN PODS
                                                    (previously: BLUE)
```

### Kubernetes Layout

```
Namespace: blue-green
├── Deployments
│   ├── blue-deployment  (v1 – current stable)
│   └── green-deployment (v2 – new candidate)
└── Service
    └── webapp-service   ← selector.version = "blue" OR "green"
```

---

## 🗂️ Project Structure

```
blue-green-deployment/
├── app/
│   ├── app.py              # Flask web application (versioned UI)
│   ├── requirements.txt    # Python dependencies
│   └── Dockerfile          # Multi-stage Docker build
├── k8s/
│   ├── blue-deployment.yaml
│   ├── green-deployment.yaml
│   └── service.yaml        # Traffic router + Namespace
├── scripts/
│   ├── setup.sh            # Bootstrap environment
│   └── switch-traffic.sh   # Manual traffic control
├── Jenkinsfile             # Full CI/CD pipeline
└── README.md
```

---

## 🚀 Quick Start (Local – Minikube)

### Prerequisites
- Docker, Minikube, kubectl installed
- Minikube running: `minikube start`

### 1. Clone & Configure

```bash
git clone https://github.com/YOUR_USERNAME/blue-green-deployment.git
cd blue-green-deployment

# Update image references in k8s/blue-deployment.yaml and k8s/green-deployment.yaml
# Replace YOUR_DOCKERHUB_USERNAME with your actual username
```

### 2. Build & Push Docker Images

```bash
# Build v1 (blue)
docker build --build-arg APP_VERSION=v1 \
  -t YOUR_DOCKERHUB_USERNAME/blue-green-app:v1 ./app

# Build v2 (green)
docker build --build-arg APP_VERSION=v2 \
  -t YOUR_DOCKERHUB_USERNAME/blue-green-app:v2 ./app

docker push YOUR_DOCKERHUB_USERNAME/blue-green-app:v1
docker push YOUR_DOCKERHUB_USERNAME/blue-green-app:v2
```

### 3. Bootstrap the Environment

```bash
chmod +x scripts/*.sh
./scripts/setup.sh
```

### 4. Access the App

```bash
minikube service webapp-service -n blue-green --url
```

---

## 🔀 Traffic Switching

```bash
# Check current state
./scripts/switch-traffic.sh status

# Promote green (new version) to live
./scripts/switch-traffic.sh green

# Rollback to blue (stable version)
./scripts/switch-traffic.sh blue

# Or use kubectl directly
kubectl patch svc webapp-service -n blue-green \
  -p '{"spec":{"selector":{"app":"webapp","version":"green"}}}'
```

---

## ⚙️ Jenkins Pipeline Setup

### Required Credentials (Jenkins → Manage → Credentials)

| ID | Type | Description |
|---|---|---|
| `DOCKERHUB_CREDS` | Username/Password | Docker Hub login |
| `KUBECONFIG_FILE` | Secret File | kubeconfig for your cluster |

### Pipeline Parameters

| Parameter | Options | Description |
|---|---|---|
| `DEPLOY_COLOR` | blue / green | Target slot for new version |
| `APP_VERSION` | v1 / v2 | Version tag to deploy |
| `SKIP_TESTS` | true / false | Bypass smoke tests |

### Pipeline Stages

```
Checkout → Build Image → Push Image → Deploy to Slot
    → Smoke Tests → Manual Approval → Switch Traffic
```

On failure: automatic rollback restores traffic to the safe slot.

---

## 🔄 Blue-Green Strategy Explained

| Concept | Description |
|---|---|
| **Blue** | Current stable version serving live traffic |
| **Green** | New version deployed but receiving no traffic |
| **Traffic Switch** | One `kubectl patch` command; instant, zero-downtime |
| **Rollback** | Another patch command; seconds to revert |
| **Idle Slot** | Always kept warm — ready for next deployment |

### Why Blue-Green?

- ✅ Zero downtime during releases
- ✅ Instant rollback capability
- ✅ Full production validation before traffic switch
- ✅ Safe, predictable release process
- ✅ No complex canary weight management

---

## 📋 Validation Checklist

- [ ] Both deployments healthy (`kubectl get pods -n blue-green`)
- [ ] Service routes to correct slot (`kubectl get svc -n blue-green`)
- [ ] Health endpoint returns 200 (`/health`)
- [ ] Version shown in UI matches deployed image
- [ ] Traffic switch completes in < 5 seconds
- [ ] Rollback tested and verified

---

## 🏫 Learning Outcomes

After this project you will understand:
- Blue-Green deployment mechanics used in production
- Kubernetes service selectors as traffic routers
- Jenkins pipeline with approval gates and rollback logic
- Docker multi-stage builds for smaller, secure images
- Safe release practices and zero-downtime deployments
