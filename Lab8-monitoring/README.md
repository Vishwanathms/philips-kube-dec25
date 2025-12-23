# Prometheus and Grafana on EKS with Terraform

This Terraform configuration deploys a complete monitoring stack on your EKS cluster using the kube-prometheus-stack Helm chart, which includes:

- **Prometheus** - Metrics collection and storage
- **Grafana** - Visualization and dashboards
- **Alertmanager** - Alert management
- **Prometheus Operator** - Kubernetes operator for Prometheus
- **Node Exporter** - Hardware and OS metrics
- **Kube State Metrics** - Kubernetes cluster metrics

## What Gets Deployed

### Core Components

1. **Prometheus Server**
   - 50Gi persistent storage
   - 15 days data retention
   - Auto-discovery of ServiceMonitors
   - Pre-configured scrape configs for Kubernetes

2. **Grafana**
   - 10Gi persistent storage
   - Pre-installed dashboards (Kubernetes, Nodes, Pods, RabbitMQ)
   - LoadBalancer service for external access
   - Admin credentials configured

3. **Alertmanager** (optional)
   - 5Gi persistent storage
   - Basic alert routing configuration

4. **Exporters**
   - Node Exporter on all nodes
   - Kube State Metrics for cluster state

## Prerequisites

- EKS cluster running
- kubectl configured with admin access
- Terraform >= 1.0
- Helm provider access

## Quick Start

### 1. Configure Variables

```bash
cd Lab8-monitoring/terraform

# Copy example config
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

Update:
```hcl
cluster_name           = "your-eks-cluster-name"
aws_region             = "us-east-1"
grafana_admin_password = "YourSecurePassword123!"
```

### 2. Deploy

```bash
# Initialize Terraform
terraform init

# Review the plan
terraform plan

# Apply configuration
terraform apply
```

Deployment takes approximately 5-10 minutes.

### 3. Access Grafana

```bash
# Get the LoadBalancer URL
terraform output grafana_url

# Get admin password
terraform output -raw grafana_admin_password

# Or use port-forward
kubectl port-forward -n monitoring svc/kube-prometheus-stack-grafana 3000:80

# Access at http://localhost:3000
# Username: admin
# Password: (from terraform output)
```

### 4. Access Prometheus

```bash
# Port-forward to Prometheus
kubectl port-forward -n monitoring svc/kube-prometheus-stack-prometheus 9090:9090

# Access at http://localhost:9090
```

### 5. Access Alertmanager

```bash
# Port-forward to Alertmanager
kubectl port-forward -n monitoring svc/kube-prometheus-stack-alertmanager 9093:9093

# Access at http://localhost:9093
```

## Verification

### Check All Resources

```bash
# View all monitoring resources
kubectl get all -n monitoring

# Check Prometheus pods
kubectl get pods -n monitoring -l app.kubernetes.io/name=prometheus

# Check Grafana pods
kubectl get pods -n monitoring -l app.kubernetes.io/name=grafana

# Check persistent volumes
kubectl get pvc -n monitoring
```

### Verify Prometheus Targets

1. Open Prometheus UI (http://localhost:9090)
2. Navigate to **Status → Targets**
3. Verify all targets are UP:
   - kube-state-metrics
   - node-exporter
   - kubelet
   - kubernetes-apiservers
   - prometheus

### Verify Grafana Dashboards

1. Open Grafana UI
2. Navigate to **Dashboards**
3. You should see pre-installed dashboards:
   - Kubernetes / Compute Resources / Cluster
   - Kubernetes / Compute Resources / Namespace
   - Node Exporter Full
   - RabbitMQ Overview

## Configuration

### Storage

Modify storage sizes in `terraform.tfvars`:

```hcl
prometheus_storage_size = "100Gi"  # Increase for more retention
grafana_storage_size    = "20Gi"
```

### Retention Period

```hcl
prometheus_retention = "30d"  # Keep data for 30 days
```

### Disable Alertmanager

```hcl
enable_alertmanager = false
```

### Custom Dashboards

Add JSON dashboard files to `dashboards/` directory and they'll be automatically imported.

## Monitoring Your Application

### Enable Metrics in Python App

Add prometheus_client to your app:

```python
from prometheus_client import Counter, Histogram, generate_latest

# Define metrics
REQUEST_COUNT = Counter('http_requests_total', 'Total HTTP requests')
REQUEST_LATENCY = Histogram('http_request_duration_seconds', 'HTTP request latency')

# Metrics endpoint
@app.route('/metrics')
def metrics():
    return generate_latest()
```

### Create ServiceMonitor

The Terraform already creates a ServiceMonitor for apps with label `app.kubernetes.io/name=python-rabbitmq-app`.

Verify:
```bash
kubectl get servicemonitor -n monitoring python-app-monitor
```

### Query Application Metrics

In Prometheus UI, try queries:
```promql
# Request rate
rate(http_requests_total[5m])

# Pod CPU usage
rate(container_cpu_usage_seconds_total{namespace="default",pod=~"python-rabbitmq-app.*"}[5m])

# Pod memory
container_memory_working_set_bytes{namespace="default",pod=~"python-rabbitmq-app.*"}
```

## Pre-configured Dashboards

### Kubernetes Cluster Dashboard
- Overall cluster health
- Node resource usage
- Pod status and counts
- Namespace resource quotas

### Node Exporter Dashboard
- CPU, Memory, Disk, Network per node
- System load and uptime
- File system usage

### RabbitMQ Dashboard
- Queue depth and message rates
- Connections and channels
- Memory and disk usage

### Custom Application Dashboard
- Application-specific metrics
- Request rates and latency
- Error rates
- Custom business metrics

## Alert Configuration

### View Active Alerts

```bash
# In Prometheus UI
# Navigate to: Alerts

# Or via CLI
kubectl exec -n monitoring prometheus-kube-prometheus-stack-prometheus-0 -- \
  promtool query instant http://localhost:9090 ALERTS
```

### Default Alert Rules

The stack comes with pre-configured alerts:
- Node down
- High CPU usage
- High memory usage
- Pod crash looping
- Persistent volume filling up
- Kubernetes API server errors

### Add Custom Alerts

Create a PrometheusRule:

```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: custom-alerts
  namespace: monitoring
spec:
  groups:
  - name: application
    rules:
    - alert: HighErrorRate
      expr: rate(http_requests_total{status="500"}[5m]) > 0.1
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: High error rate detected
```

## Troubleshooting

### Prometheus not scraping targets

```bash
# Check ServiceMonitor
kubectl get servicemonitor -n monitoring

# Check Prometheus logs
kubectl logs -n monitoring prometheus-kube-prometheus-stack-prometheus-0

# Verify service has correct labels
kubectl get svc -n default --show-labels
```

### Grafana can't connect to Prometheus

```bash
# Check Grafana logs
kubectl logs -n monitoring deployment/kube-prometheus-stack-grafana

# Verify Prometheus service
kubectl get svc -n monitoring kube-prometheus-stack-prometheus
```

### Storage issues

```bash
# Check PVC status
kubectl get pvc -n monitoring

# Check StorageClass
kubectl get storageclass

# Describe PVC for events
kubectl describe pvc -n monitoring
```

### High memory usage

```bash
# Reduce retention period in terraform.tfvars
prometheus_retention = "7d"

# Or reduce storage size and restart
kubectl delete pod -n monitoring prometheus-kube-prometheus-stack-prometheus-0
```

## Useful Queries

### CPU Usage

```promql
# Per pod
sum(rate(container_cpu_usage_seconds_total{namespace="default"}[5m])) by (pod)

# Per namespace
sum(rate(container_cpu_usage_seconds_total[5m])) by (namespace)

# Cluster total
sum(rate(container_cpu_usage_seconds_total[5m]))
```

### Memory Usage

```promql
# Per pod
sum(container_memory_working_set_bytes{namespace="default"}) by (pod)

# Per node
sum(node_memory_MemTotal_bytes - node_memory_MemAvailable_bytes) by (instance)
```

### Network Traffic

```promql
# Receive rate
rate(container_network_receive_bytes_total[5m])

# Transmit rate
rate(container_network_transmit_bytes_total[5m])
```

### HPA Metrics

```promql
# Current replicas
kube_horizontalpodautoscaler_status_current_replicas

# Desired replicas
kube_horizontalpodautoscaler_status_desired_replicas

# CPU target vs current
kube_horizontalpodautoscaler_spec_target_metric / 
kube_horizontalpodautoscaler_status_current_metric
```

## Cleanup

```bash
# Remove all monitoring resources
terraform destroy

# Or manually
helm uninstall kube-prometheus-stack -n monitoring
kubectl delete namespace monitoring
```

## Cost Optimization

### For Development/Testing

```hcl
# Smaller storage
prometheus_storage_size = "20Gi"
grafana_storage_size    = "5Gi"

# Shorter retention
prometheus_retention = "7d"

# Disable Alertmanager
enable_alertmanager = false
```

### For Production

```hcl
# Larger storage
prometheus_storage_size = "100Gi"

# Longer retention
prometheus_retention = "30d"

# Enable all features
enable_alertmanager = true
```

## Integration with Lab7 Application

The monitoring stack automatically discovers and monitors the Python-RabbitMQ application from Lab7 if it has the correct labels.

Verify integration:
```bash
# Check ServiceMonitor
kubectl get servicemonitor -n monitoring python-app-monitor

# In Prometheus UI, check targets
# Should see python-rabbitmq-app endpoints

# In Grafana
# Import the custom dashboard for the application
```

## Next Steps

1. Configure Alertmanager with email/Slack notifications
2. Add custom PrometheusRules for your application
3. Create custom Grafana dashboards
4. Set up long-term storage with Thanos or Cortex
5. Enable Grafana authentication with OAuth
6. Configure backup for Grafana dashboards

## References

- [kube-prometheus-stack Documentation](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [PromQL Basics](https://prometheus.io/docs/prometheus/latest/querying/basics/)
