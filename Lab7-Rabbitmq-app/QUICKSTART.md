# Quick Start Guide

## Prerequisites Check

```bash
./scripts/check-prerequisites.sh default
```

## Deploy Everything

```bash
# 1. Update configuration
# Edit app-chart/values.yaml with your RDS endpoint and ECR image

# 2. Build and push Docker image
cd app
docker build -t <your-ecr-repo>:latest .
docker push <your-ecr-repo>:latest

# 3. Deploy
cd ..
./scripts/deploy.sh default latest
```

## Test & Monitor

```bash
# Quick functionality test
./scripts/quick-test.sh python-rabbitmq-app default

# Monitor HPA (in separate terminal)
./scripts/monitor-hpa.sh default

# Load test to trigger autoscaling
./scripts/load-test.sh python-rabbitmq-app default 300 10
```

## Access Services

```bash
# API
kubectl port-forward svc/python-rabbitmq-app 8080:80
curl http://localhost:8080/health

# RabbitMQ Management UI
kubectl port-forward svc/rabbitmq-management 15672:15672
# Visit http://localhost:15672 (user/password)
```

## Check Scaling

```bash
# Watch HPA in action
kubectl get hpa -w

# Watch pods being created/deleted
kubectl get pods -w

# Check resource usage
kubectl top pods
```

## Common Commands

```bash
# Publish a message
curl -X POST http://localhost:8080/publish \
  -H "Content-Type: application/json" \
  -d '{"message": "Test", "task_id": "task_1"}'

# View tasks
curl http://localhost:8080/tasks | jq '.'

# Generate CPU load
curl "http://localhost:8080/stress?iterations=5000000"

# View statistics
curl http://localhost:8080/stats | jq '.'
```

## Cleanup

```bash
helm uninstall python-rabbitmq-app rabbitmq -n default
```
