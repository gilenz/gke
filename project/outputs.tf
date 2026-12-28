# Consumed by the layers above through terraform_remote_state. Renaming any of
# these breaks the layer that reads it, so treat them as an interface.

output "project_id" {
  value = var.project_id
}

output "project_number" {
  value = data.google_project.this.number
}

output "region" {
  value = var.region
}

output "apis_ready" {
  description = <<-EOT
    Exists so the layers above can depend on API enablement having settled.
    Enablement is eventually consistent; without the wait, the first create
    after it fails with SERVICE_DISABLED and succeeds on a retry.
  EOT
  value       = time_sleep.apis_ready.id
}

output "registry_host" {
  description = "Docker registry host. `gcloud auth configure-docker <this>` before pushing."
  value       = "${var.region}-docker.pkg.dev"
}

output "image_prefix" {
  description = "Prefix for image names pushed to this registry."
  value       = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.apps.repository_id}"
}
