terraform {
  required_version = ">= 1.5"

  backend "gcs" {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/network"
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

# Reads the layer below. These are an interface: if an output is renamed over
# there, this fails with "Unsupported attribute" rather than anything helpful.
data "terraform_remote_state" "project" {
  backend = "gcs"
  config = {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/project"
  }
}
