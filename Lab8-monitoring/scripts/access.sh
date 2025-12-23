#!/bin/bash

# Quick access script to open port-forwards for monitoring services

NAMESPACE="monitoring"

echo "================================================"
echo "Monitoring Services Access"
echo "================================================"
echo ""
echo "Starting port-forwards for:"
echo "- Grafana: http://localhost:3000"
echo "- Prometheus: http://localhost:9090"
echo "- Alertmanager: http://localhost:9093"
echo ""
echo "Press Ctrl+C to stop all port-forwards"
echo "================================================"
echo ""

# Function to cleanup on exit
cleanup() {
    echo ""
    echo "Stopping all port-forwards..."
    kill $(jobs -p) 2>/dev/null
    exit 0
}

trap cleanup SIGINT SIGTERM

# Start port-forwards
kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-grafana 3000:80 &
kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-prometheus 9090:9090 &
kubectl port-forward -n $NAMESPACE svc/kube-prometheus-stack-alertmanager 9093:9093 &

# Wait for port-forwards to establish
sleep 3

echo "Services are now accessible:"
echo ""
echo "Grafana:       http://localhost:3000"
echo "  Username: admin"
echo "  Password: (run: terraform output -raw grafana_admin_password)"
echo ""
echo "Prometheus:    http://localhost:9090"
echo "Alertmanager:  http://localhost:9093"
echo ""
echo "Press Ctrl+C to stop..."

# Wait indefinitely
wait
