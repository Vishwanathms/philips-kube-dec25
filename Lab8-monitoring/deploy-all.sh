#!/bin/bash

# Complete deployment script with ServiceMonitor

set -e

NAMESPACE="monitoring"

echo "================================================"
echo "Step 1: Deploy Prometheus Stack"
echo "================================================"
echo ""

cd terraform

# Check if terraform.tfvars exists
if [ ! -f "terraform.tfvars" ]; then
    echo "Error: terraform.tfvars not found!"
    echo "Please copy terraform.tfvars.example to terraform.tfvars"
    exit 1
fi

# Initialize and apply
terraform init
terraform apply -auto-approve

echo ""
echo "================================================"
echo "Step 2: Wait for CRDs to be ready"
echo "================================================"
echo ""

echo "Waiting 30 seconds for CRDs to be registered..."
sleep 30

# Verify CRDs are installed
echo "Checking ServiceMonitor CRD..."
kubectl get crd servicemonitors.monitoring.coreos.com 2>/dev/null
if [ $? -eq 0 ]; then
    echo "✓ ServiceMonitor CRD is ready"
else
    echo "✗ ServiceMonitor CRD not found, waiting longer..."
    sleep 30
fi

echo ""
echo "================================================"
echo "Step 3: Apply ServiceMonitor"
echo "================================================"
echo ""

cd ..
kubectl apply -f servicemonitor.yaml

echo ""
echo "================================================"
echo "Deployment Complete!"
echo "================================================"
echo ""

cd terraform
terraform output access_commands

echo ""
echo "ServiceMonitor created:"
kubectl get servicemonitor -n $NAMESPACE python-app-monitor

echo ""
echo "Access Grafana with:"
echo "kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-grafana 3000:80"
