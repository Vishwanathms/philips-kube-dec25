## 1️⃣ Prerequisite Checks (MANDATORY)

### ✅ Check Metrics Server

HPA **will NOT work** without metrics.

```bash
kubectl get pods -n kube-system | grep metrics-server
```

```bash
kubectl get apiservices | grep metrics
```

Expected:

```
v1beta1.metrics.k8s.io   True
```

Test metrics API:

```bash
kubectl top nodes
kubectl top pods -n <namespace>
```

---

## 2️⃣ Verify Deployment Is HPA-Ready

### ✅ Deployment resource requests (CRITICAL)

HPA uses **CPU/Memory requests**, not limits.

```bash
kubectl get deployment <deployment-name> -n <namespace> -o yaml | grep -A5 resources

example
kubectl get deployment python-app -n u16 -o yaml | grep -A5 resources
```

Expected:

```yaml
resources:
  requests:
    cpu: "100m"
    memory: "128Mi"
```

If requests are missing → **HPA will never scale**

---

## 3️⃣ Check HPA Object

### 🔍 Basic HPA details

```bash
kubectl get hpa -n <namespace>
```

```bash
kubectl describe hpa <hpa-name> -n <namespace>
```

Look for:

* Current vs Target CPU
* Desired replicas
* LastScaleTime
* Events

---

## 4️⃣ Live HPA Monitoring (MOST IMPORTANT)

### 🔥 Watch HPA in real time

```bash
kubectl get hpa -n <namespace> -w
```

### 🔥 Watch pods scale

```bash
kubectl get pods -n <namespace> -w
```

### 🔥 Watch deployment replicas

```bash
kubectl get deploy <deployment-name> -n <namespace> -w
```

---

## 5️⃣ Generate Load (CPU Stress Test)

### Option A: Using `kubectl exec` (Quickest)

```bash
kubectl exec -n <namespace> -it <pod-name> -- sh
```

Inside container:

```bash
while true; do :; done
```

OR if `stress` exists:

```bash
stress --cpu 2
```

---

### Option B: Dedicated Load Generator Pod (BEST PRACTICE)

```bash
kubectl run loadgen -n <namespace> \
  --image=busybox \
  --restart=Never \
  -- /bin/sh -c "while true; do wget -q -O- http://<service-name>; done"
```

---

## 6️⃣ Observe Metrics During Load

```bash
kubectl top pods -n <namespace>
```

```bash
kubectl top pod <pod-name> -n <namespace>
```

Expected:

* CPU usage ↑
* HPA scales replicas ↑

---

## 7️⃣ Confirm Scaling Events

```bash
kubectl describe hpa <hpa-name> -n <namespace>
```

Look under **Events**:

```
ScalingReplicaSet: New size: 5; reason: cpu utilization above target
```

---

## 8️⃣ Verify Scale-Up Limits

```bash
kubectl get hpa <hpa-name> -n <namespace> -o yaml
```

Check:

```yaml
minReplicas: 1
maxReplicas: 10
```

---

## 9️⃣ Test Scale-Down Behavior

### Stop load

```bash
kubectl delete pod loadgen -n <namespace>
```

### Watch scale down (takes 5–10 mins by default)

```bash
kubectl get hpa -n <namespace> -w
```

```bash
kubectl get pods -n <namespace> -w
```

---

## 🔟 Advanced HPA Checks (Interview + Production)

### Check HPA algorithm inputs

```bash
kubectl get --raw /apis/metrics.k8s.io/v1beta1/pods
```

### Check deployment annotations

```bash
kubectl get deploy <deployment-name> -n <namespace> -o jsonpath='{.metadata.annotations}'
```

### Validate autoscaling API

```bash
kubectl api-resources | grep autoscaling
```

---

## 1️⃣1️⃣ Common HPA Failure Scenarios (VERY IMPORTANT)

| Symptom                   | Root Cause               | Fix                       |
| ------------------------- | ------------------------ | ------------------------- |
| `unknown / <unknown>`     | Metrics server missing   | Install metrics-server    |
| No scale                  | CPU requests missing     | Add requests              |
| Scale up only             | Scale-down stabilization | Wait / tune behavior      |
| EKS Fargate no scale      | Missing CPU request      | Mandatory for Fargate     |
| `FailedGetResourceMetric` | Metrics API error        | Check metrics-server logs |

---

## 1️⃣2️⃣ Metrics-Server Debug

```bash
kubectl logs -n kube-system deploy/metrics-server
```

```bash
kubectl describe pod -n kube-system -l k8s-app=metrics-server
```

---

## 1️⃣3️⃣ Cleanup (Lab Reset)

```bash
kubectl delete hpa <hpa-name> -n <namespace>
kubectl delete pod loadgen -n <namespace>
```

---

