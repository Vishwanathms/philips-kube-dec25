output "grafana_admin_password" {
  description = "Grafana admin password"
  value       = var.grafana_admin_password
  sensitive   = true
}

output "grafana_url" {
  description = "Grafana LoadBalancer URL"
  value       = length(kubernetes_service.grafana_lb.status) > 0 && length(kubernetes_service.grafana_lb.status[0].load_balancer) > 0 && length(kubernetes_service.grafana_lb.status[0].load_balancer[0].ingress) > 0 ? "http://${kubernetes_service.grafana_lb.status[0].load_balancer[0].ingress[0].hostname}" : "LoadBalancer provisioning - use port-forward for now"
}

output "prometheus_url" {
  description = "Prometheus LoadBalancer URL (if enabled)"
  value       = var.enable_alertmanager && length(kubernetes_service.prometheus_lb) > 0 && length(kubernetes_service.prometheus_lb[0].status) > 0 && length(kubernetes_service.prometheus_lb[0].status[0].load_balancer) > 0 && length(kubernetes_service.prometheus_lb[0].status[0].load_balancer[0].ingress) > 0 ? "http://${kubernetes_service.prometheus_lb[0].status[0].load_balancer[0].ingress[0].hostname}:9090" : "Not enabled or provisioning - use port-forward"
}

output "monitoring_namespace" {
  description = "Monitoring namespace"
  value       = var.monitoring_namespace
}

output "helm_release_status" {
  description = "Helm release status"
  value       = helm_release.kube_prometheus_stack.status
}

output "access_commands" {
  description = "Commands to access services"
  sensitive = true
  value = <<-EOT
    
    Access Grafana:
    ===============
    
    Option 1 - LoadBalancer (if created):
    Get URL with: terraform output grafana_url
    Username: admin
    Password: ${var.grafana_admin_password}
    
    Option 2 - Port Forward:
    kubectl port-forward -n ${var.monitoring_namespace} svc/kube-prometheus-stack-grafana 3000:80
    URL: http://localhost:3000
    
    Access Prometheus:
    ==================
    
    Port Forward:
    kubectl port-forward -n ${var.monitoring_namespace} svc/kube-prometheus-stack-prometheus 9090:9090
    URL: http://localhost:9090
    
    Access Alertmanager:
    ====================
    
    Port Forward:
    kubectl port-forward -n ${var.monitoring_namespace} svc/kube-prometheus-stack-alertmanager 9093:9093
    URL: http://localhost:9093
    
    Useful Commands:
    ================
    
    # Check all monitoring resources
    kubectl get all -n ${var.monitoring_namespace}
    
    # View Prometheus targets
    # Navigate to Prometheus UI -> Status -> Targets
    
    # View ServiceMonitors
    kubectl get servicemonitors -n ${var.monitoring_namespace}
    
    # View PrometheusRules
    kubectl get prometheusrules -n ${var.monitoring_namespace}
    
    # Get Grafana admin password
    terraform output -raw grafana_admin_password
    
  EOT
}

output "grafana_port_forward_command" {
  description = "Command to port-forward Grafana"
  value       = "kubectl port-forward -n ${var.monitoring_namespace} svc/kube-prometheus-stack-grafana 3000:80"
}

output "prometheus_port_forward_command" {
  description = "Command to port-forward Prometheus"
  value       = "kubectl port-forward -n ${var.monitoring_namespace} svc/kube-prometheus-stack-prometheus 9090:9090"
}
