#!/bin/bash

# Deployment Script for Python-RabbitMQ Application

set -e

NAMESPACE=${1:-"default"}
IMAGE_TAG=${2:-"latest"}

echo "================================================"
echo "Deploying Python-RabbitMQ Application with HPA"
echo "================================================"
echo "Namespace: $NAMESPACE"
echo "Image Tag: $IMAGE_TAG"
echo "================================================"
echo ""

# Create namespace if it doesn't exist
echo "1. Creating namespace..."
kubectl create namespace $NAMESPACE --dry-run=client -o yaml | kubectl apply -f -

echo ""
echo "2. Installing RabbitMQ..."
helm upgrade --install rabbitmq ./rabbitmq-chart \
    --namespace $NAMESPACE \
    --wait \
    --timeout 5m

echo ""
echo "3. Waiting for RabbitMQ to be ready..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=rabbitmq -n $NAMESPACE --timeout=300s

echo ""
echo "4. Installing Python Application..."
echo "NOTE: Update app-chart/values.yaml with your RDS endpoint and ECR image before deploying!"
echo ""
read -p "Have you updated values.yaml? (y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Please update app-chart/values.yaml first, then run this script again."
    exit 1
fi

helm upgrade --install python-rabbitmq-app ./app-chart \
    --namespace $NAMESPACE \
    --set image.tag=$IMAGE_TAG \
    --wait \
    --timeout 5m

echo ""
echo "5. Waiting for application to be ready..."
kubectl wait --for=condition=ready pod -l app.kubernetes.io/component=api -n $NAMESPACE --timeout=300s

echo ""
echo "================================================"
echo "Deployment Complete!"
echo "================================================"
echo ""
echo "Resources created:"
kubectl get all -n $NAMESPACE -l app.kubernetes.io/instance=python-rabbitmq-app,app.kubernetes.io/instance=rabbitmq
echo ""
echo "HPA Status:"
kubectl get hpa -n $NAMESPACE
echo ""
echo "Next steps:"
echo "1. Run './scripts/check-prerequisites.sh $NAMESPACE' to verify HPA setup"
echo "2. Run './scripts/quick-test.sh python-rabbitmq-app $NAMESPACE' to test the application"
echo "3. Run './scripts/monitor-hpa.sh $NAMESPACE' to monitor autoscaling"
echo "4. Run './scripts/load-test.sh python-rabbitmq-app $NAMESPACE' to test autoscaling"
echo ""
