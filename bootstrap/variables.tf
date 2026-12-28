variable "project_id" {
  description = "GCP project that owns the Terraform state bucket."
  type        = string
}

variable "region" {
  description = "Region for the state bucket. Keep it the same as the cluster region."
  type        = string
  default     = "us-central1"
}

variable "state_bucket_name" {
  description = <<-EOT
    Globally unique name for the state bucket. GCS bucket names share one
    namespace across all of GCP, so this must not collide with any other
    project's bucket.
  EOT
  type        = string
}
