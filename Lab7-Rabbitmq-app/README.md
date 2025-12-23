# Lab 7: Auto-Scaling Python Application with RabbitMQ and RDS

## Overview

This lab demonstrates Horizontal Pod Autoscaling (HPA) for a Python application that integrates with RabbitMQ for message queuing and AWS RDS (PostgreSQL) for data persistence. The application automatically scales based on CPU and memory metrics.

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                         EKS Cluster                         │
│                                                             │
│  ┌──────────────────────────────────────────────────────┐  │
│  │  Python API Pods (2-10 replicas)                     │  │
│  │  - Flask REST API                                    │  │
│  │  - Publishes messages to RabbitMQ                    │  │
│  │  - Stores data in RDS                                │  │
│  │  - HPA: CPU 70%, Memory 80%                          │  │
│  └────────┬──────────────────────────┬──────────────────┘  │
│           │                          │                      │
│           ▼                          ▼                      │
│  ┌────────────────┐        ┌────────────────┐              │
│  │   RabbitMQ     │        │  Consumer Pods │              │
│  │   StatefulSet  │◄───────│  (1-8 replicas)│              │
│  │   - Queue Mgmt │        │  - Process Msgs│              │
│  │   - Persistence│        │  - Update RDS  │              │
│  └────────────────┘        │  - HPA: CPU60% │              │
│                            └────────┬───────┘              │
│                                     │                       │
└─────────────────────────────────────┼───────────────────────┘
                                      │
                            ┌─────────▼────────┐
                            │   AWS RDS        │
                            │   PostgreSQL     │
                            │   (External)     │
                            └──────────────────┘
```

## Components

### 1. Python Application
- **API Server**: Flask-based REST API for publishing messages
- **Consumer**: Background worker processing RabbitMQ messages
- **Endpoints**:
  - `GET /health` - Health check
  - `GET /readiness` - Readiness check
  - `POST /publish` - Publish message to queue
  - `GET /tasks` - Get task list from database
  - `GET /stats` - Get task statistics
  - `GET /stress` - CPU stress test endpoint

### 2. RabbitMQ
- Message broker for task queuing
- Persistent storage with StatefulSet
- Management UI on port 15672

### 3. PostgreSQL (RDS)
- External managed database
- Stores task metadata and status

### 4. Horizontal Pod Autoscaler (HPA)
- **API HPA**: Min 2, Max 10 replicas
  - CPU target: 70%
  - Memory target: 80%
- **Consumer HPA**: Min 1, Max 8 replicas
  - CPU target: 60%
  - Memory target: 75%

## Prerequisites

1. **AWS Account** with:
   - EKS cluster running
   - RDS PostgreSQL instance
   - ECR repository for Docker images

2. **Tools**:
   - `kubectl` configured for your EKS cluster
   - `helm` v3+
   - `docker` for building images
   - `aws-cli` configured

3. **Kubernetes**:
   - Metrics Server installed
   - Resource requests/limits configured

## Setup Instructions

### Step 1: Create RDS Instance

```bash
# Using AWS Console or CLI
aws rds create-db-instance \
    --db-instance-identifier my-app-db \
    --db-instance-class db.t3.micro \
    --engine postgres \
    --master-username postgres \
    --master-user-password YourPassword123 \
    --allocated-storage 20 \
    --vpc-security-group-ids sg-xxxxx \
    --db-name appdb \
    --publicly-accessible false

# Get RDS endpoint
aws rds describe-db-instances \
    --db-instance-identifier my-app-db \
    --query 'DBInstances[0].Endpoint.Address' \
    --output text
```

### Step 2: Build and Push Docker Image

```bash
cd Lab7/app

# Build the image
docker build -t python-rabbitmq-app:latest .

# Tag for ECR
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
AWS_REGION="us-east-1"
ECR_REPO="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/python-rabbitmq-app"

docker tag python-rabbitmq-app:latest ${ECR_REPO}:latest

# Login to ECR
aws ecr get-login-password --region ${AWS_REGION} | docker login --username AWS --password-stdin ${ECR_REPO}

# Create ECR repository if needed
aws ecr create-repository --repository-name python-rabbitmq-app --region ${AWS_REGION} || true

# Push image
docker push ${ECR_REPO}:latest
```

### Step 3: Configure Helm Values

Edit [app-chart/values.yaml](app-chart/values.yaml):

```yaml
image:
  repository: "<your-account-id>.dkr.ecr.us-east-1.amazonaws.com/python-rabbitmq-app"
  tag: "latest"

database:
  host: "your-rds-endpoint.us-east-1.rds.amazonaws.com"
  password: "YourPassword123"

rabbitmq:
  host: "rabbitmq"  # Keep this as-is (Kubernetes service name)
  password: "password"  # Change in production!
```

### Step 4: Install Metrics Server (if not installed)

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Verify
kubectl get deployment metrics-server -n kube-system
```

### Step 5: Deploy the Application

```bash
cd Lab7

# Make scripts executable
chmod +x scripts/*.sh

# Run deployment script
./scripts/deploy.sh <namespace> <image-tag>

# Or deploy manually:
NAMESPACE="default"

# Deploy RabbitMQ
helm install rabbitmq ./rabbitmq-chart --namespace $NAMESPACE

# Deploy Application
helm install python-rabbitmq-app ./app-chart --namespace $NAMESPACE
```

### Step 6: Verify Installation

```bash
# Check prerequisites
./scripts/check-prerequisites.sh default

# Expected output should show:
# ✓ metrics-server is installed
# ✓ metrics-server is working
# ✓ Pod metrics are available
# ✓ HPA v2 API is available
```

## Testing & Monitoring

### Quick Functionality Test

```bash
./scripts/quick-test.sh python-rabbitmq-app default
```

This tests:
- Health and readiness endpoints
- Message publishing
- Task retrieval
- Statistics
- CPU stress endpoint

### Monitor HPA in Real-Time

```bash
./scripts/monitor-hpa.sh default
```

Opens a live dashboard showing:
- HPA status and metrics
- Pod counts and status
- Resource usage
- Recent HPA events

### Load Testing for Autoscaling

```bash
# Run load test for 5 minutes with 10 concurrent threads
./scripts/load-test.sh python-rabbitmq-app default 300 10
```

Watch as:
1. CPU usage increases
2. HPA detects high utilization
3. New pods are created
4. Load distributes across pods
5. After test ends, pods scale down

### Manual Testing

```bash
# Port-forward to access the API
kubectl port-forward -n default svc/python-rabbitmq-app 8080:80

# In another terminal:

# Publish messages
curl -X POST http://localhost:8080/publish \
  -H "Content-Type: application/json" \
  -d '{"message": "Hello World", "task_id": "task_001"}'

# Get tasks
curl http://localhost:8080/tasks | jq '.'

# Get statistics
curl http://localhost:8080/stats | jq '.'

# Trigger CPU load
curl "http://localhost:8080/stress?iterations=10000000"
```

## Checking HPA Status

```bash
# View HPA status
kubectl get hpa -n default

# Expected output:
# NAME                              REFERENCE                        TARGETS         MINPODS   MAXPODS   REPLICAS
# python-rabbitmq-app-api-hpa       Deployment/...-api              15%/70%, 20%/80%   2         10        2
# python-rabbitmq-app-consumer-hpa  Deployment/...-consumer         10%/60%, 15%/75%   1         8         1

# Describe HPA for details
kubectl describe hpa python-rabbitmq-app-api-hpa -n default

# View HPA events
kubectl get events -n default --field-selector involvedObject.kind=HorizontalPodAutoscaler
```

## Monitoring Commands

```bash
# Check pod resource usage
kubectl top pods -n default

# Check node resource usage
kubectl top nodes

# View pod metrics
kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/default/pods | jq '.'

# Watch deployments scaling
watch kubectl get deployments -n default

# Check RabbitMQ queue status (via management UI)
kubectl port-forward -n default svc/rabbitmq-management 15672:15672
# Visit http://localhost:15672 (user/password)
```

## Understanding HPA Behavior

### Scale-Up Behavior
- **Trigger**: When CPU > 70% OR Memory > 80% for 15 seconds
- **Action**: Adds up to 100% more pods (doubles) or +2 pods, whichever is greater
- **Max**: Won't exceed 10 pods for API

### Scale-Down Behavior
- **Stabilization**: Waits 60 seconds before scaling down
- **Action**: Removes up to 50% of pods per cycle
- **Protection**: Maintains minimum replica count

### Example HPA Configuration

```yaml
behavior:
  scaleUp:
    stabilizationWindowSeconds: 0      # Scale up immediately
    policies:
    - type: Percent
      value: 100                       # Double the pods
      periodSeconds: 15
    - type: Pods
      value: 2                         # Or add 2 pods
      periodSeconds: 15
    selectPolicy: Max                  # Use the larger value
  
  scaleDown:
    stabilizationWindowSeconds: 60     # Wait 60s before scaling down
    policies:
    - type: Percent
      value: 50                        # Remove up to 50% of pods
      periodSeconds: 15
```

## Troubleshooting

### HPA shows "unknown" for metrics

```bash
# Check metrics-server logs
kubectl logs -n kube-system deployment/metrics-server

# Ensure resource requests are set
kubectl get deployment python-rabbitmq-app-api -o yaml | grep -A 5 resources
```

### Pods not scaling

```bash
# Check HPA conditions
kubectl describe hpa python-rabbitmq-app-api-hpa

# Verify metrics are available
kubectl top pods

# Check for errors in events
kubectl get events --sort-by='.lastTimestamp'
```

### Application can't connect to RDS

```bash
# Check security group allows EKS nodes
# Verify RDS endpoint in values.yaml
# Check pod logs
kubectl logs -n default deployment/python-rabbitmq-app-api

# Test connectivity from pod
kubectl exec -it <pod-name> -- psql -h <rds-endpoint> -U postgres -d appdb
```

### RabbitMQ connection issues

```bash
# Check RabbitMQ status
kubectl get pods -l app.kubernetes.io/name=rabbitmq

# View RabbitMQ logs
kubectl logs rabbitmq-0

# Port-forward to management UI
kubectl port-forward svc/rabbitmq-management 15672:15672
```

## Cleanup

```bash
# Delete application
helm uninstall python-rabbitmq-app -n default
helm uninstall rabbitmq -n default

# Delete namespace (if created)
kubectl delete namespace <your-namespace>

# Delete RDS instance
aws rds delete-db-instance \
    --db-instance-identifier my-app-db \
    --skip-final-snapshot
```

## Key Learnings

1. **HPA requires metrics-server** - Essential for CPU/Memory-based scaling
2. **Resource requests are mandatory** - HPA calculates percentage based on requests
3. **Stabilization windows prevent flapping** - Avoid rapid scale up/down cycles
4. **Multiple metrics work together** - OR condition: scales if ANY metric threshold is exceeded
5. **Custom metrics possible** - Can integrate with Prometheus for queue depth, custom metrics

## Next Steps

- Implement KEDA for queue-based autoscaling
- Add Prometheus metrics
- Configure VPA (Vertical Pod Autoscaler)
- Set up alerting with CloudWatch
- Implement Circuit Breakers
- Add distributed tracing

## References

- [Kubernetes HPA Documentation](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- [HPA Walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)
- [Metrics Server](https://github.com/kubernetes-sigs/metrics-server)
- [RabbitMQ on Kubernetes](https://www.rabbitmq.com/kubernetes/operator/operator-overview.html)
