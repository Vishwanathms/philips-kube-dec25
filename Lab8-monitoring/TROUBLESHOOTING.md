# Troubleshooting Guide

## Common Issues and Solutions

### Issue 1: ServiceMonitor CRD Error

**Error:**
```
Error: API did not recognize GroupVersionKind from manifest (CRD may not be installed)
no matches for kind "ServiceMonitor" in group "monitoring.coreos.com"
```

**Solution:**
The ServiceMonitor CRD is installed by the Helm chart, so it must be applied separately after the initial deployment.

**Option 1: Use the complete deployment script**
```bash
chmod +x deploy-all.sh
./deploy-all.sh
```

**Option 2: Manual two-step process**
```bash
# Step 1: Deploy the stack
cd terraform
terraform apply -auto-approve

# Step 2: Wait and apply ServiceMonitor
sleep 30
cd ..
kubectl apply -f servicemonitor.yaml
```

**Option 3: Deploy without ServiceMonitor**
The ServiceMonitor is commented out in main.tf. Apply the YAML manually later:
```bash
kubectl apply -f servicemonitor.yaml
```

### Issue 2: LoadBalancer URL Not Available

**Error:**
Output shows "LoadBalancer provisioning - use port-forward for now"

**Solution:**
AWS LoadBalancers take 2-5 minutes to provision. Wait and re-run:
```bash
terraform refresh
terraform output grafana_url
```

Or use port-forwarding:
```bash
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80
```

### Issue 3: Helm Repository Not Found

**Error:**
```
Error: chart "kube-prometheus-stack" not found in https://prometheus-community.github.io/helm-charts
```

**Solution:**
Add the Helm repository manually:
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
```

Then run terraform apply again.

### Issue 4: Insufficient Permissions

**Error:**
```
Error: Unauthorized
```

**Solution:**
Ensure your kubectl context has admin permissions:
```bash
# Check current context
kubectl config current-context

# Update kubeconfig
aws eks update-kubeconfig --name your-cluster-name --region us-east-1

# Verify permissions
kubectl auth can-i create namespace
```

### Issue 5: Storage Class Not Found

**Error:**
```
Error: PersistentVolumeClaim is stuck in Pending
```

**Solution:**
Check available storage classes:
```bash
kubectl get storageclass
```

Update terraform.tfvars with the correct storage class:
```hcl
storage_class = "gp3"  # or whatever is available
```

### Issue 6: Prometheus Pods Not Starting

**Symptoms:**
- Pods stuck in Pending or CrashLoopBackOff
- Insufficient CPU/Memory

**Solution:**
Check pod status:
```bash
kubectl get pods -n monitoring
kubectl describe pod -n monitoring prometheus-kube-prometheus-stack-prometheus-0
```

Reduce resource requirements in values/prometheus-stack-values.yaml:
```yaml
prometheus:
  prometheusSpec:
    resources:
      requests:
        cpu: 250m
        memory: 1Gi
      limits:
        cpu: 1000m
        memory: 2Gi
```

### Issue 7: Grafana Can't Connect to Prometheus

**Symptoms:**
- Grafana shows "Prometheus data source not working"

**Solution:**
Verify Prometheus service:
```bash
kubectl get svc -n monitoring kube-prometheus-stack-prometheus
```

Check Grafana datasource configuration:
- Login to Grafana
- Go to Configuration → Data Sources
- Edit Prometheus datasource
- URL should be: `http://kube-prometheus-stack-prometheus.monitoring:9090`

### Issue 8: Metrics Not Showing

**Symptoms:**
- Dashboards empty
- No metrics in Prometheus

**Solution:**
Check metrics-server is installed:
```bash
kubectl get deployment metrics-server -n kube-system

# If not installed:
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

Verify Prometheus targets:
1. Port-forward Prometheus: `kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090`
2. Open http://localhost:9090
3. Go to Status → Targets
4. All targets should be "UP"

### Issue 9: Out of Storage Space

**Symptoms:**
- Prometheus pod evicted
- PVC full

**Solution:**
Increase storage size:
```hcl
# In terraform.tfvars
prometheus_storage_size = "100Gi"
```

Or reduce retention:
```hcl
prometheus_retention = "7d"
```

### Issue 10: Terraform State Locked

**Error:**
```
Error: Error acquiring the state lock
```

**Solution:**
Force unlock (use with caution):
```bash
terraform force-unlock <lock-id>
```

## Verification Commands

### Check All Resources
```bash
kubectl get all -n monitoring
```

### Check Helm Release
```bash
helm list -n monitoring
helm status kube-prometheus-stack -n monitoring
```

### Check CRDs
```bash
kubectl get crd | grep monitoring
```

### Check Persistent Volumes
```bash
kubectl get pvc -n monitoring
kubectl get pv
```

### Check Logs
```bash
# Prometheus
kubectl logs -n monitoring prometheus-kube-prometheus-stack-prometheus-0

# Grafana
kubectl logs -n monitoring deployment/kube-prometheus-stack-grafana

# Prometheus Operator
kubectl logs -n monitoring deployment/kube-prometheus-stack-operator
```

### Test Connectivity
```bash
# From inside cluster
kubectl run -it --rm debug --image=curlimages/curl --restart=Never -- \
  curl http://kube-prometheus-stack-prometheus.monitoring:9090/-/healthy
```

## Clean Slate Approach

If all else fails, start fresh:

```bash
# Destroy everything
cd terraform
terraform destroy -auto-approve

# Clean up any remaining resources
kubectl delete namespace monitoring

# Wait for namespace to be fully deleted
kubectl get namespace monitoring

# Redeploy
terraform apply -auto-approve
```

## Getting Help

1. Check Terraform output for detailed errors
2. Review pod logs: `kubectl logs -n monitoring <pod-name>`
3. Check events: `kubectl get events -n monitoring --sort-by='.lastTimestamp'`
4. Verify prerequisites:
   - EKS cluster is running
   - kubectl configured correctly
   - Sufficient cluster resources
   - Storage class available

## Success Criteria

After successful deployment, you should see:

```bash
$ kubectl get pods -n monitoring
NAME                                                     READY   STATUS    RESTARTS   AGE
alertmanager-kube-prometheus-stack-alertmanager-0        2/2     Running   0          5m
kube-prometheus-stack-grafana-xxx                        3/3     Running   0          5m
kube-prometheus-stack-kube-state-metrics-xxx             1/1     Running   0          5m
kube-prometheus-stack-operator-xxx                       1/1     Running   0          5m
kube-prometheus-stack-prometheus-node-exporter-xxx       1/1     Running   0          5m
prometheus-kube-prometheus-stack-prometheus-0            2/2     Running   0          5m
```

All pods should be Running with READY count matching.
