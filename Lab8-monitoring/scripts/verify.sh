#!/bin/bash

# Verification script for monitoring stack

NAMESPACE="monitoring"

echo "================================================"
echo "Monitoring Stack Verification"
echo "================================================"
echo ""

echo "1. Checking namespace..."
kubectl get namespace $NAMESPACE 2>/dev/null
if [ $? -ne 0 ]; then
    echo "✗ Namespace $NAMESPACE not found"
    exit 1
fi
echo "✓ Namespace exists"
echo ""

echo "2. Checking Helm release..."
helm list -n $NAMESPACE | grep kube-prometheus-stack
if [ $? -eq 0 ]; then
    echo "✓ Helm release found"
else
    echo "✗ Helm release not found"
fi
echo ""

echo "3. Checking Prometheus..."
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=prometheus
PROM_READY=$(kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=prometheus -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}')
if [ "$PROM_READY" == "True" ]; then
    echo "✓ Prometheus is ready"
else
    echo "✗ Prometheus is not ready"
fi
echo ""

echo "4. Checking Grafana..."
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=grafana
GRAFANA_READY=$(kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=grafana -o jsonpath='{.items[0].status.conditions[?(@.type=="Ready")].status}')
if [ "$GRAFANA_READY" == "True" ]; then
    echo "✓ Grafana is ready"
else
    echo "✗ Grafana is not ready"
fi
echo ""

echo "5. Checking Prometheus Operator..."
kubectl get pods -n $NAMESPACE -l app.kubernetes.io/name=prometheus-operator
echo ""

echo "6. Checking Node Exporter..."
kubectl get daemonset -n $NAMESPACE kube-prometheus-stack-prometheus-node-exporter
echo ""

echo "7. Checking Kube State Metrics..."
kubectl get deployment -n $NAMESPACE kube-prometheus-stack-kube-state-metrics
echo ""

echo "8. Checking Persistent Volumes..."
kubectl get pvc -n $NAMESPACE
echo ""

echo "9. Checking Services..."
kubectl get svc -n $NAMESPACE
echo ""

echo "10. Checking ServiceMonitors..."
kubectl get servicemonitor -n $NAMESPACE | head -10
echo ""

echo "11. Testing Prometheus API..."
kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-prometheus 9090:9090 &
PF_PID=$!
sleep 3

PROM_STATUS=$(curl -s http://localhost:9090/-/healthy)
if [ "$PROM_STATUS" == "Prometheus is Healthy." ]; then
    echo "✓ Prometheus API is responding"
else
    echo "✗ Prometheus API is not responding"
fi

kill $PF_PID 2>/dev/null
echo ""

echo "12. Checking Grafana datasources..."
echo "   (Manually verify in Grafana UI: Configuration → Data Sources)"
echo ""

echo "================================================"
echo "Verification Complete!"
echo "================================================"
echo ""
echo "Access Grafana:"
echo "kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-grafana 3000:80"
echo "Then visit: http://localhost:3000"
echo ""
