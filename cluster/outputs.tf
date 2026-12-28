output "cluster_name" {
  value = google_container_cluster.this.name
}

output "cluster_location" {
  value = google_container_cluster.this.location
}

output "cluster_id" {
  value = google_container_cluster.this.id
}

output "fleet_membership" {
  value = google_gke_hub_membership.this.membership_id
}

output "get_credentials_command" {
  description = <<-EOT
    Use this, NOT `gcloud container clusters get-credentials`.

    The clusters command writes a kubeconfig pointing at the private endpoint
    IP, which is unreachable from a laptop. This one writes the Connect gateway
    endpoint.
  EOT
  value       = "gcloud container fleet memberships get-credentials ${google_gke_hub_membership.this.membership_id} --project ${var.project_id}"
}
