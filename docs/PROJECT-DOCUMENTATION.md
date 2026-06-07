# Project 3 – Blue-Green Deployment: Documentation & Learnings

## What is Blue-Green Deployment?

Blue-Green Deployment is a **release strategy** that eliminates downtime and reduces risk by running two identical production environments called **Blue** and **Green**.

At any time, only one environment is live (receiving real user traffic). The other sits warm and idle, ready to become live in seconds. When a new version is ready:

1. Deploy the new version to the idle slot
2. Run tests against the idle slot directly
3. A single command switches the Kubernetes service selector — all traffic instantly flows to the new version
4. The old version stays up for instant rollback

---

## How Traffic Switching Works

The entire mechanism is controlled by one Kubernetes service and its `selector` field:

```yaml
# webapp-service points to BLUE
spec:
  selector:
    app: webapp
    version: blue   ← only blue pods receive traffic

# Switch to GREEN (one command, ~0 seconds downtime)
kubectl patch svc webapp-service -n blue-green \
  -p '{"spec":{"selector":{"app":"webapp","version":"green"}}}'
```

Kubernetes immediately updates the endpoints list. In-flight requests complete on blue pods; new connections go to green. No restart, no reload, no downtime.

---

## CI/CD Pipeline Walkthrough

### Stage 1 — Checkout
Jenkins pulls the latest code from GitHub and extracts the short git commit hash. This hash becomes part of the Docker image tag for full traceability (e.g. `v2-a3f91bc`).

### Stage 2 — Build Docker Image
A multi-stage Dockerfile builds the application:
- Stage 1 installs Python dependencies into an isolated directory
- Stage 2 copies only the runtime artifacts into a clean slim image
- Result: a small, secure image with no build tools

### Stage 3 — Push to Registry
The image is pushed to Docker Hub using stored Jenkins credentials. The build number and git hash are both tagged for auditability.

### Stage 4 — Deploy to Inactive Slot
`kubectl set image` updates the inactive deployment (blue or green) to the new image. `kubectl rollout status` waits until all new pods pass their readiness probes before proceeding.

### Stage 5 — Smoke Tests
A health check runs inside the new pod via `kubectl exec`. It verifies:
- `/health` endpoint returns `{ "status": "healthy" }`
- Version number matches what was deployed
- Environment colour matches the slot

### Stage 6 — Manual Approval Gate
Pipeline pauses and waits for a human operator to confirm the switch. This is the safety checkpoint where the team can inspect metrics, error rates, and logs before committing to the switch.

### Stage 7 — Switch Traffic
`kubectl patch` updates the service selector. A verification step confirms the patch was applied. If this stage fails, the `post { failure }` block automatically rolls back.

---

## Rollback Strategy

Rollback is just another traffic switch — there is no re-deployment involved.

```bash
# Instant rollback: repoint service to old slot
./scripts/switch-traffic.sh blue

# Or using kubectl directly
kubectl patch svc webapp-service -n blue-green \
  -p '{"spec":{"selector":{"app":"webapp","version":"blue"}}}'
```

Time to rollback: **< 5 seconds**. The old version never stopped running.

---

## Blue-Green vs Other Strategies

| Strategy | Downtime | Rollback speed | Complexity | Traffic split |
|---|---|---|---|---|
| **Blue-Green** | Zero | Instant | Medium | All-or-nothing |
| Rolling Update | Near-zero | Slow (re-deploy) | Low | Gradual by pod |
| Canary | Zero | Fast | High | % based |
| Recreate | Yes | Slow | Very low | All-or-nothing |

Blue-Green is the right choice when:
- You need instant rollback capability
- Your application doesn't support mixed-version traffic
- You want full production validation before switching

---

## Kubernetes Concepts Used

**Deployments** manage the desired state of pods. Setting `replicas: 3` ensures three pod copies run at all times for resilience.

**Labels and selectors** are the key mechanism. Each pod carries `version: blue` or `version: green`. The service selector acts like a filter — only pods whose labels match the selector receive traffic.

**Readiness probes** prevent a bad deploy from ever going live. Kubernetes won't mark a pod as ready until the `/health` endpoint returns 200. The pipeline's `rollout status` command waits for all pods to be ready before continuing.

**`kubectl patch`** performs a partial in-place update to a resource — here used to update just the `spec.selector` of the service without touching anything else.

---

## Validation Checklist

After every deployment, verify:

```bash
# 1. Both deployments have all pods running
kubectl get pods -n blue-green -o wide

# 2. Service is pointing to the correct slot
kubectl get svc webapp-service -n blue-green -o jsonpath='{.spec.selector}'

# 3. Application is accessible and shows correct version
curl http://<EXTERNAL-IP>/health

# 4. No error events in recent pod logs
kubectl logs -l app=webapp,version=green -n blue-green --tail=50
```

---

## Resume Talking Points

- "Implemented a zero-downtime Blue-Green deployment strategy on Kubernetes, switching live traffic via service selector patching"
- "Built a Jenkins pipeline with a manual approval gate, smoke tests, and automatic rollback on failure"
- "Containerised a Python web application using a multi-stage Docker build, reducing image size by eliminating build-time dependencies"
- "Managed parallel Kubernetes deployments using label-based traffic routing, enabling rollback in under 5 seconds"
