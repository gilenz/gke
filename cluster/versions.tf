terraform {
  required_version = ">= 1.5"

  backend "gcs" {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/cluster"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

data "terraform_remote_state" "project" {
  backend = "gcs"
  config = {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/project"
  }
}

data "terraform_remote_state" "network" {
  backend = "gcs"
  config = {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/network"
  }
}
