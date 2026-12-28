output "state_bucket_name" {
  description = "Put this in the root module's backend \"gcs\" block."
  value       = google_storage_bucket.state.name
}
