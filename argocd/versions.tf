terraform {
  required_version = ">= 1.5"

  backend "gcs" {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/argocd"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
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

data "terraform_remote_state" "cluster" {
  backend = "gcs"
  config = {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/cluster"
  }
}

# Kubernetes access goes through the GKE Connect gateway, not the cluster
# endpoint. The control plane is private and unreachable from anywhere outside
# the VPC, so a provider pointed at it cannot connect.
#
# This is also the reason Argo CD lives in its own state: the helm provider
# needs a reachable cluster to plan. With the cluster destroyed, `terraform
# plan` fails here - but the project, network and cluster layers still plan
# fine, which they would not if this provider lived alongside them.
data "google_client_config" "default" {}

locals {
  gateway_host = "https://connectgateway.googleapis.com/v1/projects/${data.terraform_remote_state.project.outputs.project_number}/locations/global/gkeMemberships/${data.terraform_remote_state.cluster.outputs.fleet_membership}"
}

provider "helm" {
  kubernetes {
    host  = local.gateway_host
    token = data.google_client_config.default.access_token
  }
}
