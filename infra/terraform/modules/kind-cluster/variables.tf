variable "cluster_name" { type = string }
variable "worker_count" { type = number }
variable "node_image" { type = string }
variable "http_port" { type = number }
variable "https_port" { type = number }
variable "pod_cidr" { type = string }
variable "service_cidr" { type = string }
variable "kubeconfig_path" { type = string }
