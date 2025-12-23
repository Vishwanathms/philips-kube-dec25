#!/bin/bash

# Load Testing Script for Python-RabbitMQ Application
# This script generates load to test HPA autoscaling

# Configuration
APP_SERVICE=${1:-"python-rabbitmq-app"}
NAMESPACE=${2:-"default"}
DURATION=${3:-300}  # 5 minutes default
THREADS=${4:-10}

echo "================================================"
echo "Load Testing Script for HPA Validation"
echo "================================================"
echo "Service: $APP_SERVICE"
echo "Namespace: $NAMESPACE"
echo "Duration: $DURATION seconds"
echo "Concurrent threads: $THREADS"
echo "================================================"

# Get the service endpoint
echo "Getting service endpoint..."
SERVICE_IP=$(kubectl get svc $APP_SERVICE -n $NAMESPACE -o jsonpath='{.spec.clusterIP}')
SERVICE_PORT=$(kubectl get svc $APP_SERVICE -n $NAMESPACE -o jsonpath='{.spec.ports[0].port}')

if [ -z "$SERVICE_IP" ]; then
    echo "Error: Could not find service $APP_SERVICE in namespace $NAMESPACE"
    exit 1
fi

SERVICE_URL="http://${SERVICE_IP}:${SERVICE_PORT}"
echo "Service URL: $SERVICE_URL"
echo ""

# Test 1: CPU Load Test
echo "========================================="
echo "Test 1: CPU Load Test (Stress Endpoint)"
echo "========================================="
echo "This will trigger CPU-based autoscaling"
echo ""

END_TIME=$((SECONDS + DURATION))

run_cpu_test() {
    while [ $SECONDS -lt $END_TIME ]; do
        curl -s "${SERVICE_URL}/stress?iterations=5000000" > /dev/null
        sleep 0.1
    done
}

# Start multiple background processes
for i in $(seq 1 $THREADS); do
    run_cpu_test &
done

# Monitor HPA while test is running
monitor_hpa() {
    echo "Monitoring HPA status..."
    while [ $SECONDS -lt $END_TIME ]; do
        echo "----------------------------------------"
        date
        kubectl get hpa -n $NAMESPACE
        echo ""
        kubectl top pods -n $NAMESPACE --selector=app.kubernetes.io/component=api
        echo ""
        sleep 10
    done
}

monitor_hpa

# Wait for all background jobs to complete
wait

echo ""
echo "CPU Load Test completed!"
echo ""

# Test 2: Memory Load Test
echo "========================================="
echo "Test 2: Message Queue Load Test"
echo "========================================="
echo "This will test RabbitMQ message processing"
echo ""

MESSAGES=100
echo "Publishing $MESSAGES messages..."

for i in $(seq 1 $MESSAGES); do
    curl -s -X POST "${SERVICE_URL}/publish" \
        -H "Content-Type: application/json" \
        -d "{\"message\": \"Test message $i\", \"task_id\": \"task_$i\"}" > /dev/null
    
    if [ $((i % 10)) -eq 0 ]; then
        echo "Published $i messages..."
    fi
done

echo ""
echo "All messages published!"
echo ""

# Show statistics
echo "========================================="
echo "Final Statistics"
echo "========================================="
echo ""
echo "HPA Status:"
kubectl get hpa -n $NAMESPACE
echo ""
echo "Pod Status:"
kubectl get pods -n $NAMESPACE --selector=app.kubernetes.io/name=python-rabbitmq-app
echo ""
echo "Resource Usage:"
kubectl top pods -n $NAMESPACE --selector=app.kubernetes.io/name=python-rabbitmq-app
echo ""
echo "Task Statistics:"
curl -s "${SERVICE_URL}/stats" | jq '.' || echo "Stats endpoint not available"
echo ""

echo "Load test complete!"
