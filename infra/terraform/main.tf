module "cluster_local" {
  source = "./modules/kind-cluster"

  cluster_name    = var.cluster_name
  worker_count    = var.worker_count
  node_image      = var.node_image
  http_port       = var.http_port
  https_port      = var.https_port
  pod_cidr        = var.pod_cidr
  service_cidr    = var.service_cidr
  kubeconfig_path = abspath("${path.root}/../../.local/kubeconfig")
}
