variable "project_id" {
  description = "GCP project to build into."
  type        = string
}

variable "region" {
  description = "Region for regional resources in this layer."
  type        = string
  default     = "us-central1"
}

variable "cluster_name" {
  description = "Used only to label resources that belong to this cluster's stack."
  type        = string
  default     = "gke-dev"
}

variable "billing_account" {
  description = "Billing account id, for the budget alert."
  type        = string
}

variable "budget_amount" {
  description = <<-EOT
    Budget ceiling, in the billing account's own currency. This account bills
    in ILS, so 750 is roughly USD 200. Alerts fire at 50% and 100%.
    This only notifies - GCP has no hard spend cap.
  EOT
  type        = number
  default     = 750
}
