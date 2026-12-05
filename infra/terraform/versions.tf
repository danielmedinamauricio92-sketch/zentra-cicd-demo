terraform {
  required_version = "~> 1.17.0"

  required_providers {
    kind = {
      source  = "tehcyx/kind"
      version = "0.13.0"
    }
  }

  backend "local" {
    path = "../../.local/terraform.tfstate"
  }
}

provider "kind" {}
