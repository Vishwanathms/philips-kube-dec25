#!/bin/bash

# HPA Monitoring Script
# Continuously monitors HPA status and pod metrics

NAMESPACE=${1:-"default"}
INTERVAL=${2:-5}

echo "================================================"
echo "HPA Monitoring Dashboard"
echo "================================================"
echo "Namespace: $NAMESPACE"
echo "Refresh Interval: ${INTERVAL}s"
echo "Press Ctrl+C to stop"
echo "================================================"
echo ""

while true; do
    clear
    echo "================================================"
    echo "HPA Status - $(date)"
    echo "================================================"
    echo ""
    
    echo "HORIZONTAL POD AUTOSCALERS:"
    echo "-------------------------------------------"
    kubectl get hpa -n $NAMESPACE
    echo ""
    
    echo "POD STATUS:"
    echo "-------------------------------------------"
    kubectl get pods -n $NAMESPACE --selector=app.kubernetes.io/name=python-rabbitmq-app -o wide
    echo ""
    
    echo "RESOURCE USAGE (CPU/Memory):"
    echo "-------------------------------------------"
    kubectl top pods -n $NAMESPACE --selector=app.kubernetes.io/name=python-rabbitmq-app 2>/dev/null || echo "Metrics not available (metrics-server required)"
    echo ""
    
    echo "DEPLOYMENT STATUS:"
    echo "-------------------------------------------"
    kubectl get deployments -n $NAMESPACE --selector=app.kubernetes.io/name=python-rabbitmq-app
    echo ""
    
    echo "HPA EVENTS (Last 10):"
    echo "-------------------------------------------"
    kubectl get events -n $NAMESPACE --field-selector involvedObject.kind=HorizontalPodAutoscaler --sort-by='.lastTimestamp' | tail -10
    echo ""
    
    echo "Refreshing in ${INTERVAL}s... (Ctrl+C to stop)"
    sleep $INTERVAL
done
