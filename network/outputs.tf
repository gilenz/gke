output "network_id" {
  value = google_compute_network.this.id
}

output "subnetwork_id" {
  value = google_compute_subnetwork.this.id
}

output "pods_range_name" {
  value = "pods"
}

output "services_range_name" {
  value = "services"
}

output "nat_name" {
  description = "Cloud NAT gateway - the largest single line on the bill."
  value       = google_compute_router_nat.this.name
}
