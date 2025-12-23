# Example terraform.tfvars
# Copy this to terraform.tfvars and update with your values

cluster_name              = "my-eks-cluster"
aws_region                = "us-west-2"
monitoring_namespace      = "monitoring"
grafana_admin_password    = "ChangeMe123!"
prometheus_retention      = "15d"
prometheus_storage_size   = "50Gi"
grafana_storage_size      = "10Gi"
enable_alertmanager       = true
storage_class             = "gp2"
