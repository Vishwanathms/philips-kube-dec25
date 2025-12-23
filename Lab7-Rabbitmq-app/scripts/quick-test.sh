#!/bin/bash

# Quick Test Script for Application Functionality

APP_SERVICE=${1:-"python-rabbitmq-app"}
NAMESPACE=${2:-"default"}

echo "================================================"
echo "Application Quick Test"
echo "================================================"

# Port forward to access the service
echo "Setting up port-forward to service..."
kubectl port-forward -n $NAMESPACE svc/$APP_SERVICE 8080:80 &
PF_PID=$!

# Wait for port-forward to establish
sleep 3

BASE_URL="http://localhost:8080"

echo ""
echo "1. Testing Health Endpoint..."
curl -s "$BASE_URL/health" | jq '.'

echo ""
echo "2. Testing Readiness Endpoint..."
curl -s "$BASE_URL/readiness" | jq '.'

echo ""
echo "3. Publishing Test Messages..."
for i in {1..5}; do
    echo "Publishing message $i..."
    curl -s -X POST "$BASE_URL/publish" \
        -H "Content-Type: application/json" \
        -d "{\"message\": \"Test message $i\", \"task_id\": \"test_$i\"}" | jq '.'
done

echo ""
echo "4. Checking Task List..."
curl -s "$BASE_URL/tasks" | jq '.tasks | .[0:5]'

echo ""
echo "5. Getting Statistics..."
curl -s "$BASE_URL/stats" | jq '.'

echo ""
echo "6. Testing CPU Stress (light)..."
curl -s "$BASE_URL/stress?iterations=1000000" | jq '.'

echo ""
echo "================================================"
echo "Test Complete!"
echo "================================================"

# Cleanup
kill $PF_PID 2>/dev/null
