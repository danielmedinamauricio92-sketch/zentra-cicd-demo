output "cluster_name" {
  description = "Cluster administrado por Terraform."
  value       = var.cluster_name
}

output "context_name" {
  description = "Contexto que se debe indicar al ejecutar kubectl."
  value       = module.cluster_local.context_name
}

output "kubeconfig_path" {
  description = "Ruta local de las credenciales, excluida de Git."
  value       = module.cluster_local.kubeconfig_path
  sensitive   = true
}
