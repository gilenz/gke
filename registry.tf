# Artifact Registry for images built from this account's own repositories.
#
# The node service account already holds roles/artifactregistry.reader (see
# cluster.tf), and the registry lives in the same project as the cluster, so
# pods pull without any imagePullSecret.

resource "google_artifact_registry_repository" "apps" {
  project       = var.project_id
  location      = var.region
  repository_id = "apps"
  format        = "DOCKER"
  description   = "Container images for applications deployed to ${var.cluster_name}"

  # Storage is billed per GB. A learning registry accumulates dev tags that are
  # never pulled again, so keep only what is recent and let the rest expire.
  cleanup_policies {
    id     = "keep-recent"
    action = "KEEP"
    most_recent_versions {
      keep_count = 5
    }
  }

  cleanup_policies {
    id     = "delete-old"
    action = "DELETE"
    condition {
      older_than = "2592000s" # 30 days
    }
  }

  depends_on = [time_sleep.apis_ready]
}

output "registry_host" {
  description = "Docker registry host. `gcloud auth configure-docker <this>` before pushing."
  value       = "${var.region}-docker.pkg.dev"
}

output "image_prefix" {
  description = "Prefix for image names pushed to this registry."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.apps.repository_id}"
}
