
# 🔬 Lab: Flask + Redis Application Validation (Namespace `u16`)
* Note: since our context is already pointed to the Namespace, we can ignore the "-n <namespace>" in the below commands

---

## 1️⃣ Pre-Checks (Cluster & Context)

```bash
kubectl cluster-info
kubectl get nodes -o wide
kubectl config current-context
```

Verify namespace exists:

```bash
kubectl get ns u16
```

If not created:

```bash
kubectl create ns u16
```

---

## 2️⃣ Apply the Manifests

```bash
kubectl apply -f Lab1
```

Verify resources were created:

```bash
kubectl get all -n u16
```

---

## 3️⃣ Deployment Verification

### Check deployments

```bash
kubectl get deployments -n u16
```

Expected:

* `flask-redis-pp` → 3 replicas
* `redis-pp` → 1 replica

### Check replica status

```bash
kubectl describe deployment flask-redis-pp -n u16
kubectl describe deployment redis-pp -n u16
```

---

## 4️⃣ Pod Validation

### List pods with node details

```bash
kubectl get pods -n u16 -o wide
```

### Verify pod labels

```bash
kubectl get pods -n u16 --show-labels
```

### Check pod status in detail

```bash
kubectl describe pod -n u16 <pod-name>
```

---

## 5️⃣ Service Verification

### List services

```bash
kubectl get svc -n u16
```

Expected:

* `flask-service-pp` → NodePort
* `redis-service-pp` → ClusterIP

### Describe services

```bash
kubectl describe svc flask-service-pp -n u16
kubectl describe svc redis-service-pp -n u16
```

---

## 6️⃣ Validate Service → Pod Mapping (VERY IMPORTANT)

### Endpoints must NOT be empty

```bash
kubectl get endpoints -n u16
```

Specifically:

```bash
kubectl get endpoints redis-service-pp -n u16
kubectl get endpoints flask-service-pp -n u16
```

If endpoints are empty → **label mismatch issue** 🚨

---

## 7️⃣ Logs Validation

### Flask application logs

```bash
kubectl logs -n u16 -l app=flask-redis-pp
```

Single pod:

```bash
kubectl logs -n u16 <flask-pod-name>
```

### Redis logs

```bash
kubectl logs -n u16 -l app=redis-pp
```

---

## 8️⃣ Exec Into Pods (Debugging)

### Enter Flask pod

```bash
kubectl exec -it -n u16 <flask-pod-name> -- sh
```

Inside the pod, test Redis connectivity:

```bash
ping redis-service-pp
```

(Optional, if redis-cli exists)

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

## 9️⃣ Environment Variable Validation

```bash
kubectl exec -n u16 <flask-pod-name> -- env | grep REDIS
```

Expected:

```
REDIS_HOST=redis-service-pp
REDIS_PORT=6379
```

---

## 🔟 NodePort Access Test

### Get NodePort

```bash
kubectl get svc flask-service-pp -n u16
```

### Get node IP

```bash
kubectl get nodes -o wide
```

### Access application

```bash
curl http://<NODE-IP>:<NODE-PORT>
```

Example:

```bash
curl http://54.201.10.22:31234
```

---

## 1️⃣1️⃣ Scaling Test (Student Exercise)

```bash
kubectl scale deployment flask-redis-pp -n u16 --replicas=5
kubectl get pods -n u16
```

Rollback:

```bash
kubectl scale deployment flask-redis-pp -n u16 --replicas=3
```

---

## 1️⃣2️⃣ Failure Simulation (Optional Lab)

Delete a pod and observe auto-healing:

```bash
kubectl delete pod -n u16 <flask-pod-name>
kubectl get pods -n u16
```

---

## 1️⃣3️⃣ Events & Troubleshooting

```bash
kubectl get events -n u16 --sort-by=.metadata.creationTimestamp
```

---

## 1️⃣4️⃣ Cleanup Commands

```bash
kubectl delete -f Lab1
```

