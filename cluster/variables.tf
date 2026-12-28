variable "project_id" {
  description = "GCP project to build into."
  type        = string
}

variable "region" {
  description = "Region. The cluster itself is zonal; this is for the provider."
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

variable "master_cidr" {
  description = <<-EOT
    Control plane range. Must be a /28 and must not overlap the VPC - the
    control plane lives in a Google-owned VPC peered to yours.
  EOT
  type        = string
  default     = "172.16.0.0/28"
}

variable "operator_email" {
  description = <<-EOT
    The human who runs kubectl. Granted the fleet gateway roles that make
    `gcloud container fleet memberships get-credentials` work.
  EOT
  type        = string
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
