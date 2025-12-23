# Terraform configuration for Prometheus and Grafana on EKS
# This deploys kube-prometheus-stack which includes Prometheus, Grafana, and Alertmanager

terraform {
  required_version = ">= 1.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.0"
    }
  }
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "monitoring_namespace" {
  description = "Namespace for monitoring stack"
  type        = string
  default     = "monitoring"
}

variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  default     = "admin123"
  sensitive   = true
}

variable "prometheus_retention" {
  description = "Prometheus data retention period"
  type        = string
  default     = "15d"
}

variable "prometheus_storage_size" {
  description = "Prometheus storage size"
  type        = string
  default     = "50Gi"
}

variable "grafana_storage_size" {
  description = "Grafana storage size"
  type        = string
  default     = "10Gi"
}

variable "enable_alertmanager" {
  description = "Enable Alertmanager"
  type        = bool
  default     = true
}

variable "storage_class" {
  description = "Storage class for persistent volumes"
  type        = string
  default     = "gp2"
}

# Data sources
data "aws_eks_cluster" "cluster" {
  name = var.cluster_name
}

data "aws_eks_cluster_auth" "cluster" {
  name = var.cluster_name
}

# Providers
provider "aws" {
  region = var.aws_region
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.cluster.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.cluster.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.cluster.token
}

provider "helm" {
  kubernetes {
    host                   = data.aws_eks_cluster.cluster.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.cluster.certificate_authority[0].data)
    token                  = data.aws_eks_cluster_auth.cluster.token
  }
}

# Create monitoring namespace
resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = var.monitoring_namespace
    labels = {
      name = var.monitoring_namespace
      monitoring = "true"
    }
  }
}

# Deploy kube-prometheus-stack (includes Prometheus, Grafana, Alertmanager)
resource "helm_release" "kube_prometheus_stack" {
  name       = "kube-prometheus-stack"
  repository = "https://prometheus-community.github.io/helm-charts"
  chart      = "kube-prometheus-stack"
  version    = "55.5.0"  # Use latest stable version
  namespace  = kubernetes_namespace.monitoring.metadata[0].name

  values = [
    templatefile("${path.module}/values/prometheus-stack-values-fargate.yaml", {
      grafana_admin_password    = var.grafana_admin_password
      prometheus_retention      = var.prometheus_retention
      enable_alertmanager       = var.enable_alertmanager
      monitoring_namespace      = var.monitoring_namespace
    })
  ]

  timeout = 600
  wait    = true

  depends_on = [kubernetes_namespace.monitoring]
}

# Note: ServiceMonitor CRD is created by the Helm chart above
# Apply ServiceMonitor separately after initial deployment using the servicemonitor.tf file
# Or run: kubectl apply -f servicemonitor.yaml after terraform apply completes

# ConfigMap for custom Grafana dashboards
resource "kubernetes_config_map" "grafana_dashboards" {
  metadata {
    name      = "custom-dashboards"
    namespace = var.monitoring_namespace
    labels = {
      grafana_dashboard = "1"
    }
  }

  data = {
    "rabbitmq-dashboard.json" = file("${path.module}/dashboards/rabbitmq-dashboard.json")
    "application-dashboard.json" = file("${path.module}/dashboards/application-dashboard.json")
  }

  depends_on = [helm_release.kube_prometheus_stack]
}

# Service for external access to Grafana (LoadBalancer)
resource "kubernetes_service" "grafana_lb" {
  metadata {
    name      = "grafana-external"
    namespace = var.monitoring_namespace
    annotations = {
      "service.beta.kubernetes.io/aws-load-balancer-type" = "nlb"
    }
  }

  spec {
    type = "LoadBalancer"
    
    port {
      name        = "http"
      port        = 80
      target_port = 3000
      protocol    = "TCP"
    }

    selector = {
      "app.kubernetes.io/name"     = "grafana"
      "app.kubernetes.io/instance" = "kube-prometheus-stack"
    }
  }

  depends_on = [helm_release.kube_prometheus_stack]
}

# Service for external access to Prometheus (LoadBalancer) - Optional
resource "kubernetes_service" "prometheus_lb" {
  count = var.enable_alertmanager ? 1 : 0

  metadata {
    name      = "prometheus-external"
    namespace = var.monitoring_namespace
    annotations = {
      "service.beta.kubernetes.io/aws-load-balancer-type" = "nlb"
    }
  }

  spec {
    type = "LoadBalancer"
    
    port {
      name        = "http"
      port        = 9090
      target_port = 9090
      protocol    = "TCP"
    }

    selector = {
      "app.kubernetes.io/name"     = "prometheus"
      "prometheus"                 = "kube-prometheus-stack-prometheus"
    }
  }

  depends_on = [helm_release.kube_prometheus_stack]
}
