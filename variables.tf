variable "project_id" {
  description = "GCP project to build into."
  type        = string
}

variable "region" {
  description = "Region for the VPC, router and NAT."
  type        = string
  default     = "us-central1"
}

variable "zone" {
  description = <<-EOT
    Single zone for the cluster. A zonal cluster is what qualifies for GKE's
    free control plane; a regional cluster would be billed.
  EOT
  type        = string
  default     = "us-central1-a"
}

variable "cluster_name" {
  description = "Cluster name, also used as the fleet membership id."
  type        = string
  default     = "gke-dev"
}

variable "operator_email" {
  description = <<-EOT
    The human who runs kubectl. Granted the fleet gateway roles that make
    `gcloud container fleet memberships get-credentials` work.
  EOT
  type        = string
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

variable "node_count" {
  description = <<-EOT
    Fixed node count. Deliberately not autoscaled: on a learning cluster an
    autoscaler is just a way to spend money without noticing.
  EOT
  type        = number
  default     = 2
}

variable "machine_type" {
  description = "Node machine type. e2-medium is 2 vCPU / 4 GiB."
  type        = string
  default     = "e2-medium"
}
