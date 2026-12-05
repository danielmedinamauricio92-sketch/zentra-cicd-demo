locals {
  # Convertir el inicio y el fin de cada red a enteros permite detectar solapamientos.
  ipv4_ranges = {
    for name, cidr in { pods = var.pod_cidr, services = var.service_cidr } : name => [
      for host in [0, -1] : sum([
        for index, octet in split(".", cidrhost(cidr, host)) : tonumber(octet) * pow(256, 3 - index)
      ])
    ]
  }
}

resource "kind_cluster" "local" {
  name            = var.cluster_name
  node_image      = var.node_image
  wait_for_ready  = true
  kubeconfig_path = var.kubeconfig_path

  lifecycle {
    precondition {
      condition     = local.ipv4_ranges.pods[1] < local.ipv4_ranges.services[0] || local.ipv4_ranges.services[1] < local.ipv4_ranges.pods[0]
      error_message = "Las redes de Pods y Services no pueden solaparse."
    }
  }

  kind_config {
    kind        = "Cluster"
    api_version = "kind.x-k8s.io/v1alpha4"

    networking {
      api_server_address = "127.0.0.1"
      ip_family          = "ipv4"
      pod_subnet         = var.pod_cidr
      service_subnet     = var.service_cidr
    }

    node {
      role = "control-plane"

      extra_port_mappings {
        container_port = 30080
        host_port      = var.http_port
        listen_address = "127.0.0.1"
        protocol       = "TCP"
      }
      extra_port_mappings {
        container_port = 30443
        host_port      = var.https_port
        listen_address = "127.0.0.1"
        protocol       = "TCP"
      }
    }

    dynamic "node" {
      for_each = range(var.worker_count)
      content {
        role = "worker"
      }
    }
  }
}
