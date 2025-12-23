
# 🔬 Lab: Flask + Redis Helm Chart Validation (with NetworkPolicy)

**Namespace:** `u16`
**Release name (example):** `flask-redis-pp`
**Chart includes:** Deployment, Service, NetworkPolicy

---

## 1️⃣ Helm Pre-Checks

```bash
helm version
kubectl version
```

Verify namespace:

```bash
kubectl get ns u16
```

---

## 2️⃣ Helm Release Validation

### List all releases

```bash
helm list -n u16
```

Expected:

```
NAME             NAMESPACE   STATUS     REVISION
flask-redis-pp   u16         deployed   1
```

### Get release status

```bash
helm status flask-redis-pp -n u16
```

---

## 3️⃣ Rendered Manifest Inspection (VERY IMPORTANT FOR STUDENTS)

```bash
helm get manifest flask-redis-pp -n u16
```

Check:

* Deployments
* Services
* NetworkPolicy
* Labels & selectors

---

## 4️⃣ Values Validation

```bash
helm get values flask-redis-pp -n u16
```

Show default + overridden values:

```bash
helm get values flask-redis-pp -n u16 --all
```

---

## 5️⃣ Kubernetes Resource Validation

### All objects created by Helm

```bash
kubectl get all -n u16
```

### Filter by Helm labels

```bash
kubectl get all -n u16 -l app.kubernetes.io/instance=flask-redis-pp
```

---

## 6️⃣ Deployment & Pod Validation

### Deployments

```bash
kubectl get deployments -n u16
```

```bash
kubectl describe deployment flask-redis-pp -n u16
kubectl describe deployment redis-pp -n u16
```

### Pods with node placement

```bash
kubectl get pods -n u16 -o wide
```

Show labels:

```bash
kubectl get pods -n u16 --show-labels
```

---

## 7️⃣ Service Validation

```bash
kubectl get svc -n u16
```

```bash
kubectl describe svc flask-service-pp -n u16
kubectl describe svc redis-service-pp -n u16
```

---

## 8️⃣ Endpoint Validation (CRITICAL)

```bash
kubectl get endpoints -n u16
```

Specifically:

```bash
kubectl get endpoints redis-service-pp -n u16
kubectl get endpoints flask-service-pp -n u16
```

✔ Endpoints present = selectors correct
❌ No endpoints = label mismatch / NetworkPolicy issue

---

## 9️⃣ NetworkPolicy Validation (CORE PART OF THIS LAB)

### List policies

```bash
kubectl get networkpolicy -n u16
```

### Describe policy

```bash
kubectl describe networkpolicy redis-allow-flask -n u16
```

Check:

* `podSelector`
* `from` rules
* `ports`

---

## 🔟 Connectivity Test (NetworkPolicy Proof)

### Exec into Flask pod

```bash
kubectl exec -it -n u16 \
$(kubectl get pod -n u16 -l app=flask-redis-pp -o jsonpath='{.items[0].metadata.name}') \
-- sh
```

Test Redis connectivity:

```bash
ping redis-service-pp
```

If redis-cli exists:

```bash
redis-cli -h redis-service-pp -p 6379 ping
```

Expected:

```
PONG
```

Exit:

```bash
exit
```

---

## 1️⃣1️⃣ NetworkPolicy NEGATIVE TEST (Exam Favourite ⭐)

### Try connecting from another namespace (should FAIL)

```bash
kubectl run testpod --rm -it \
--image=busybox \
--namespace default -- sh
```

Inside pod:

```bash
nc -zv redis-service-pp.u16.svc.cluster.local 6379
```

Expected:

```
Connection timed out / refused
```

This **proves NetworkPolicy is working**.

---

## 1️⃣2️⃣ Logs Validation

### Flask logs

```bash
kubectl logs -n u16 -l app=flask-redis-pp
```

### Redis logs

```bash
kubectl logs -n u16 -l app=redis-pp
```

---

## 1️⃣3️⃣ Environment Variable Validation

```bash
kubectl exec -n u16 \
$(kubectl get pod -n u16 -l app=flask-redis-pp -o jsonpath='{.items[0].metadata.name}') \
-- env | grep REDIS
```

Expected:

```
REDIS_HOST=redis-service-pp
REDIS_PORT=6379
```

---

## 1️⃣4️⃣ NodePort Access Validation (If enabled in values.yaml)

```bash
kubectl get svc flask-service-pp -n u16
kubectl get nodes -o wide
```

```bash
curl http://<NODE-IP>:<NODE-PORT>
```

---

## 1️⃣5️⃣ Helm Upgrade Test (Day-2 Ops)

```bash
helm upgrade flask-redis-pp ./flask-redis \
-n u16 \
--set flask.replicaCount=5
```

Verify:

```bash
kubectl get pods -n u16
```

---

## 1️⃣6️⃣ Helm Rollback Test

```bash
helm history flask-redis-pp -n u16
```

```bash
helm rollback flask-redis-pp 1 -n u16
```

---

## 1️⃣7️⃣ Events & Troubleshooting

```bash
kubectl get events -n u16 --sort-by=.metadata.creationTimestamp
```

---

## 1️⃣8️⃣ Helm Uninstall (Cleanup)

```bash
helm uninstall flask-redis-pp -n u16
```

Verify cleanup:

```bash
kubectl get all -n u16
```
