#!/bin/bash

# Check HPA Prerequisites Script

NAMESPACE=${1:-"default"}

echo "================================================"
echo "HPA Prerequisites Check"
echo "================================================"
echo ""

echo "1. Checking if metrics-server is installed..."
kubectl get deployment metrics-server -n kube-system &> /dev/null
if [ $? -eq 0 ]; then
    echo "✓ metrics-server is installed"
    kubectl get deployment metrics-server -n kube-system
else
    echo "✗ metrics-server is NOT installed"
    echo ""
    echo "To install metrics-server:"
    echo "kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"
    echo ""
fi

echo ""
echo "2. Checking metrics-server status..."
kubectl top nodes &> /dev/null
if [ $? -eq 0 ]; then
    echo "✓ metrics-server is working"
    kubectl top nodes
else
    echo "✗ metrics-server is not working properly"
fi

echo ""
echo "3. Checking pod metrics availability..."
kubectl top pods -n $NAMESPACE &> /dev/null
if [ $? -eq 0 ]; then
    echo "✓ Pod metrics are available"
else
    echo "✗ Pod metrics are not available yet (may need to wait a few minutes)"
fi

echo ""
echo "4. Checking HPA API availability..."
kubectl api-versions | grep autoscaling/v2
if [ $? -eq 0 ]; then
    echo "✓ HPA v2 API is available"
else
    echo "✗ HPA v2 API is not available"
fi

echo ""
echo "5. Checking existing HPAs..."
kubectl get hpa -n $NAMESPACE
if [ $? -ne 0 ]; then
    echo "No HPAs found in namespace $NAMESPACE"
fi

echo ""
echo "6. Checking resource requests/limits in deployments..."
kubectl get deployments -n $NAMESPACE -o json | jq -r '.items[] | select(.metadata.labels."app.kubernetes.io/name"=="python-rabbitmq-app") | .metadata.name' | while read deployment; do
    echo "Deployment: $deployment"
    kubectl get deployment $deployment -n $NAMESPACE -o jsonpath='{.spec.template.spec.containers[0].resources}' | jq '.'
    echo ""
done

echo ""
echo "================================================"
echo "Prerequisites check complete!"
echo "================================================"
