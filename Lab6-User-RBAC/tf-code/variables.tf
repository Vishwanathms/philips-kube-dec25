# Variable definitions

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "my-eks-cluster"
}

variable "user_name" {
  description = "IAM username to create"
  type        = string
  default     = "user15"
}

variable "namespace" {
  description = "Kubernetes namespace for user access"
  type        = string
  default     = "u15"
}

variable "create_namespace" {
  description = "Whether to create the Kubernetes namespace (set to false if namespace already exists)"
  type        = bool
  default     = true
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}
