# Output values for the created resources

output "iam_user_name" {
  description = "The name of the created IAM user"
  value       = aws_iam_user.eks_readonly_user.name
}

output "iam_user_arn" {
  description = "The ARN of the created IAM user"
  value       = aws_iam_user.eks_readonly_user.arn
}

output "access_key_id" {
  description = "AWS Access Key ID for the user"
  value       = aws_iam_access_key.eks_user_key.id
  sensitive   = false
}

output "secret_access_key" {
  description = "AWS Secret Access Key for the user"
  value       = aws_iam_access_key.eks_user_key.secret
  sensitive   = true
}

output "kubernetes_namespace" {
  description = "The Kubernetes namespace where user has access"
  value       = var.namespace
}

output "kubernetes_role" {
  description = "The Kubernetes role assigned to the user"
  value       = kubernetes_role.pod_readonly.metadata[0].name
}

output "kubeconfig_command" {
  description = "Command to update kubeconfig for the new user"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name} --profile ${var.user_name}"
}

output "user_setup_instructions" {
  description = "Instructions for the user to configure their access"
  value = <<-EOT
    
    User Setup Instructions:
    ========================
    
    1. Configure AWS credentials for ${var.user_name}:
       aws configure --profile ${var.user_name}
       AWS Access Key ID: ${aws_iam_access_key.eks_user_key.id}
       AWS Secret Access Key: [Use terraform output -raw secret_access_key]
       Default region name: ${var.aws_region}
       Default output format: json
    
    2. Update kubeconfig:
       aws eks update-kubeconfig --region ${var.aws_region} --name ${var.cluster_name} --profile ${var.user_name}
    
    3. Test access (should only show pods in ${var.namespace} namespace):
       kubectl get pods -n ${var.namespace}
    
    4. Verify limited access (should be denied):
       kubectl get pods -n default
       kubectl get deployments -n ${var.namespace}
       kubectl delete pod <pod-name> -n ${var.namespace}
    
  EOT
}
