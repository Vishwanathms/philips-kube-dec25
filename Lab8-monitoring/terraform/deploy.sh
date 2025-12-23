#!/bin/bash

# Quick deployment script for Prometheus and Grafana

set -e

echo "================================================"
echo "Deploying Prometheus and Grafana to EKS"
echo "================================================"
echo ""

# Check if terraform.tfvars exists
if [ ! -f "terraform.tfvars" ]; then
    echo "Error: terraform.tfvars not found!"
    echo "Please copy terraform.tfvars.example to terraform.tfvars and update values"
    exit 1
fi

# Initialize Terraform
echo "1. Initializing Terraform..."
terraform init

# Validate configuration
echo ""
echo "2. Validating configuration..."
terraform validate

# Plan deployment
echo ""
echo "3. Planning deployment..."
terraform plan -out=tfplan

# Ask for confirmation
echo ""
read -p "Do you want to apply this plan? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Deployment cancelled"
    exit 0
fi

# Apply
echo ""
echo "4. Applying configuration..."
terraform apply tfplan

# Get outputs
echo ""
echo "================================================"
echo "Deployment Complete!"
echo "================================================"
echo ""

terraform output access_commands

echo ""
echo "Quick Access Commands:"
echo "====================="
echo ""
echo "# Grafana (port-forward):"
terraform output -raw grafana_port_forward_command
echo ""
echo ""
echo "# Prometheus (port-forward):"
terraform output -raw prometheus_port_forward_command
echo ""
echo ""
echo "# Get Grafana password:"
echo "terraform output -raw grafana_admin_password"
echo ""
