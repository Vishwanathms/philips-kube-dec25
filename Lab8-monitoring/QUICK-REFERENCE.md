# Quick Reference - Monitoring Stack

## Access URLs

### Grafana
- **URL**: http://k8s-monitori-grafanae-8d76ad221a-9f295e4935267dbf.elb.us-west-2.amazonaws.com
- **User**: admin
- **Pass**: ChangeMe123!

### Prometheus
- **URL**: http://k8s-monitori-promethe-8295426e95-4fce2e4796368c78.elb.us-west-2.amazonaws.com:9090

---

## Common Commands

### Check Status
```bash
kubectl get pods -n monitoring
kubectl get svc -n monitoring
kubectl get all -n monitoring
```

### Port Forward
```bash
# Grafana
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# Prometheus
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090
```

### View Logs
```bash
# Grafana
kubectl logs -n monitoring deployment/kube-prometheus-stack-grafana -c grafana -f

# Prometheus
kubectl logs -n monitoring statefulset/prometheus-kube-prometheus-stack-prometheus -c prometheus -f
```

### Restart Pods
```bash
# Restart Grafana
kubectl rollout restart deployment/kube-prometheus-stack-grafana -n monitoring

# Restart Prometheus
kubectl delete pod prometheus-kube-prometheus-stack-prometheus-0 -n monitoring
```

---

## Terraform Commands

```bash
cd Lab8-monitoring/terraform

# View outputs
terraform output
terraform output grafana_url
terraform output -json access_commands

# Destroy
terraform destroy -auto-approve

# Reapply
terraform apply -auto-approve
```

---

## Troubleshooting

### Pod not starting?
```bash
kubectl describe pod <POD_NAME> -n monitoring
kubectl logs <POD_NAME> -n monitoring -c <CONTAINER_NAME>
```

### LoadBalancer not accessible?
```bash
# Check service status
kubectl get svc -n monitoring

# Describe service
kubectl describe svc grafana-external -n monitoring

# Check security groups (AWS Console)
# Ensure port 80/9090 is open from your IP
```

### Grafana login issues?
```bash
# Reset password
kubectl exec -n monitoring -it deployment/kube-prometheus-stack-grafana -- \
  grafana-cli admin reset-admin-password NewPassword123!
```

---

## Important Notes

⚠️ **Fargate Configuration**:
- No persistent storage - data lost on pod restart
- No node-exporter - node metrics unavailable
- Use for dev/test or with EC2 nodes for production

🔒 **Security**:
- Change default password immediately
- Restrict LoadBalancer access by IP
- Consider using private subnets + VPN

💰 **Cost**:
- 2 Network LoadBalancers = ~$36/month
- Fargate pod costs based on vCPU/memory
- Consider using Ingress or port-forward for dev

---

## Files Reference

```
Lab8-monitoring/
├── terraform/
│   ├── main.tf                    # Terraform config
│   ├── values/
│   │   └── prometheus-stack-values-fargate.yaml  # Helm values
├── servicemonitor.yaml            # Custom monitoring
├── DEPLOYMENT-SUCCESS.md          # Full documentation
└── QUICK-REFERENCE.md            # This file
```
