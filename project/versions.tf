terraform {
  required_version = ">= 1.5"

  backend "gcs" {
    bucket = "tfstate-gke-lab-7d286b4d"
    prefix = "gke/project"
  }

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 6.0"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region

  # Required by APIs that bill against a quota project - billingbudgets is one.
  # Without these, user ADC authenticates against Google's own default client
  # project and the call fails with SERVICE_DISABLED on projects/764086051850.
  user_project_override = true
  billing_project       = var.project_id
}
