variable "cluster_name" {
  description = "Nombre del cluster local de kind."
  type        = string
  default     = "zentra-local"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.cluster_name))
    error_message = "Usar entre 2 y 31 letras minúsculas, números o guiones, empezando por una letra."
  }
}

variable "worker_count" {
  description = "Cantidad de workers. Se limita a tres para el entorno local."
  type        = number
  default     = 1
  validation {
    condition     = var.worker_count >= 1 && var.worker_count <= 3 && floor(var.worker_count) == var.worker_count
    error_message = "worker_count debe ser un entero entre 1 y 3."
  }
}

variable "node_image" {
  description = "Imagen de Kubernetes, fijada a un digest para repetir la instalación."
  type        = string
  default     = "kindest/node:v1.36.4@sha256:099e049362a1526b2db71494e1947aae99bd16290d7c895f2b7ea312e3cbfaed"
  validation {
    condition     = can(regex("^kindest/node:v[0-9]+\\.[0-9]+\\.[0-9]+@sha256:[a-f0-9]{64}$", var.node_image))
    error_message = "Usar una imagen kindest/node con versión y digest SHA-256."
  }
}

variable "http_port" {
  description = "Puerto HTTP disponible en localhost."
  type        = number
  default     = 8080
  validation {
    condition     = var.http_port >= 1024 && var.http_port <= 65535 && floor(var.http_port) == var.http_port
    error_message = "http_port debe ser un entero entre 1024 y 65535."
  }
}

variable "https_port" {
  description = "Puerto HTTPS disponible en localhost."
  type        = number
  default     = 8443
  validation {
    condition     = var.https_port >= 1024 && var.https_port <= 65535 && floor(var.https_port) == var.https_port && var.https_port != var.http_port
    error_message = "https_port debe ser un entero entre 1024 y 65535, distinto de http_port."
  }
}

variable "pod_cidr" {
  description = "Red IPv4 de los Pods dentro de Kubernetes."
  type        = string
  default     = "10.244.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.pod_cidr))
    error_message = "pod_cidr debe ser una red IPv4 en formato CIDR."
  }
}

variable "service_cidr" {
  description = "Red IPv4 de los Services; debe estar separada de la red de Pods."
  type        = string
  default     = "10.96.0.0/16"
  validation {
    condition     = can(cidrnetmask(var.service_cidr))
    error_message = "service_cidr debe ser una red IPv4 en formato CIDR."
  }
}
