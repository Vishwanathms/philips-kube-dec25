# Terraform script to create an EKS user with pod read-only access
# This creates an IAM user and maps it to Kubernetes RBAC with limited permissions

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
  }
}

# Data source to get the current EKS cluster
data "aws_eks_cluster" "cluster" {
  name = var.cluster_name
}

data "aws_eks_cluster_auth" "cluster" {
  name = var.cluster_name
}

# AWS Provider
provider "aws" {
  region = var.aws_region
}

# Kubernetes Provider - connects to EKS cluster
provider "kubernetes" {
  host                   = data.aws_eks_cluster.cluster.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.cluster.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.cluster.token
}

# Create IAM user
resource "aws_iam_user" "eks_readonly_user" {
  name = var.user_name
  path = "/eks-users/"

  tags = {
    Name        = var.user_name
    Purpose     = "EKS Pod Read-Only Access"
    ManagedBy   = "Terraform"
    Environment = "Lab"
  }
}

# Create access key for the user
resource "aws_iam_access_key" "eks_user_key" {
  user = aws_iam_user.eks_readonly_user.name
}

# IAM Policy for EKS cluster access (minimal permissions)
resource "aws_iam_policy" "eks_describe_cluster" {
  name        = "${var.user_name}-eks-describe"
  description = "Allows user to describe EKS cluster"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster",
          "eks:ListClusters"
        ]
        Resource = "*"
      }
    ]
  })
}

# Attach policy to user
resource "aws_iam_user_policy_attachment" "eks_describe_attach" {
  user       = aws_iam_user.eks_readonly_user.name
  policy_arn = aws_iam_policy.eks_describe_cluster.arn
}

# Create Kubernetes namespace (optional)
resource "kubernetes_namespace" "user_namespace" {
  count = var.create_namespace ? 1 : 0

  metadata {
    name = var.namespace
    labels = {
      name    = var.namespace
      purpose = "user-workspace"
    }
  }
}

# Create Kubernetes Role for pod read-only access
resource "kubernetes_role" "pod_readonly" {
  metadata {
    name      = "pod-readonly"
    namespace = var.namespace
  }

  rule {
    api_groups = [""]
    resources  = ["pods"]
    verbs      = ["get", "list", "watch"]
  }

  rule {
    api_groups = [""]
    resources  = ["pods/log"]
    verbs      = ["get", "list"]
  }
}

# Create RoleBinding to bind the user to the role
resource "kubernetes_role_binding" "pod_readonly_binding" {
  metadata {
    name      = "pod-readonly-binding"
    namespace = var.namespace
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.pod_readonly.metadata[0].name
  }

  subject {
    kind      = "User"
    name      = var.user_name
    api_group = "rbac.authorization.k8s.io"
  }
}

# Update aws-auth ConfigMap to map IAM user to Kubernetes user
resource "kubernetes_config_map_v1_data" "aws_auth" {
  metadata {
    name      = "aws-auth"
    namespace = "kube-system"
  }

  data = {
    mapUsers = yamlencode([
      {
        userarn  = aws_iam_user.eks_readonly_user.arn
        username = var.user_name
        groups   = []
      }
    ])
  }

  force = true
}
