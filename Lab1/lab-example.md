
## 📐 Argo CD + Helm (GitOps Model)

**Key idea**
👉 Argo CD does **not install Helm locally**
👉 Argo CD **renders Helm charts directly from Git (or Helm repo)**
👉 `helm install` is replaced by **Git commits + Argo sync**

---

# 1️⃣ Supported Helm Patterns in Argo CD

Argo CD supports **3 Helm usage models**:

| Model                              | When to use               |
| ---------------------------------- | ------------------------- |
| Helm chart in Git repo             | Most common (labs + prod) |
| External Helm repo (Bitnami, etc.) | Platform tools            |
| Helm + GitOps (values in Git)      | Best practice             |

We’ll focus on **recommended GitOps approach**.

---

# 2️⃣ Recommended Git Repository Structure

```text
gitops-helm-app/
├── charts/
│   └── python-app/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── deployment.yaml
│           ├── service.yaml
│           └── hpa.yaml
└── argocd/
    ├── app-dev.yaml
    └── app-prod.yaml
```

✔ Clean
✔ Git-driven
✔ Easy rollback
✔ Student-friendly

---

# 3️⃣ Sample Helm Chart (Minimal)

### 🔹 Chart.yaml

```yaml
apiVersion: v2
name: python-app
description: Python app deployed via Argo CD
type: application
version: 0.1.0
appVersion: "1.0"
```

---

### 🔹 values.yaml

```yaml
replicaCount: 2

image:
  repository: vishwacloudlab/py-redis-dec25
  tag: latest
  pullPolicy: IfNotPresent

service:
  type: ClusterIP
  port: 80
  targetPort: 5000

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 500m
    memory: 256Mi

hpa:
  enabled: true
  minReplicas: 2
  maxReplicas: 10
  targetCPUUtilization: 50
```

---

### 🔹 templates/hpa.yaml

```yaml
{{- if .Values.hpa.enabled }}
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: {{ include "python-app.fullname" . }}
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: {{ include "python-app.fullname" . }}
  minReplicas: {{ .Values.hpa.minReplicas }}
  maxReplicas: {{ .Values.hpa.maxReplicas }}
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: {{ .Values.hpa.targetCPUUtilization }}
{{- end }}
```

---

# 4️⃣ Argo CD Application Using Helm (Git-Based)

### 🔹 argocd/app-dev.yaml

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: python-helm-dev
  namespace: argocd
spec:
  project: default
  source:
    repoURL: https://github.com/<YOUR_ORG>/gitops-helm-app.git
    targetRevision: main
    path: charts/python-app
    helm:
      releaseName: python-dev
      valueFiles:
        - values.yaml
      parameters:
        - name: image.tag
          value: dev
  destination:
    server: https://kubernetes.default.svc
    namespace: u01
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
```

---

# 5️⃣ Environment-Specific Values (Best Practice)

### 🔹 values-dev.yaml

```yaml
replicaCount: 2
hpa:
  maxReplicas: 5
```

### 🔹 values-prod.yaml

```yaml
replicaCount: 5
hpa:
  maxReplicas: 15
```

Update Application:

```yaml
helm:
  valueFiles:
    - values-prod.yaml
```

✔ No YAML duplication
✔ Same chart, different behavior

---

# 6️⃣ Deploy Using Argo CD

```bash
kubectl apply -f argocd/app-dev.yaml
```

Verify:

```bash
argocd app list
argocd app get python-helm-dev
kubectl get pods -n u01
kubectl get hpa -n u01
```

UI shows:

* Source: Helm
* Sync: Automated
* Health: Healthy

---

# 7️⃣ GitOps Proof (Important for Labs)

❌ DO NOT run:

```bash
helm install
helm upgrade
```

✔ Instead:

* Change `values.yaml`
* Commit to Git
* Argo CD auto-syncs

Example:

```bash
git commit -am "Increase HPA max replicas"
git push
```

➡️ Argo CD reconciles automatically

---

# 8️⃣ Helm Repo (External) – Optional

Example: Install NGINX via Helm repo

```yaml
source:
  repoURL: https://kubernetes.github.io/ingress-nginx
  chart: ingress-nginx
  targetRevision: 4.10.0
  helm:
    values: |
      controller:
        replicaCount: 2
```

Used mainly for **platform components**.

---

# 9️⃣ Helm + Argo CD Best Practices (Interview Gold)

| Practice               | Reason              |
| ---------------------- | ------------------- |
| Git is source of truth | Full audit          |
| No Helm CLI in prod    | Prevent drift       |
| Use values files       | Clean overrides     |
| Enable auto-sync       | Self-healing        |
| One app per namespace  | Multi-tenancy       |
| HPA inside Helm        | Predictable scaling |

