variable "project_id" {
  description = "GCP project the cluster lives in."
  type        = string
}

variable "region" {
  description = "Region, for the provider."
  type        = string
  default     = "us-central1"
}

variable "gitops_repo_url" {
  description = "Repository Argo CD manages the cluster from."
  type        = string
  default     = "https://github.com/gilenz/gitops.git"
}

variable "gitops_revision" {
  description = "Branch the root Applications track."
  type        = string
  default     = "main"
}

variable "argocd_chart_version" {
  description = <<-EOT
    argo/argo-cd chart version. Pinned, never floating: an unpinned chart turns
    an unrelated apply into an unplanned Argo CD upgrade.
  EOT
  type        = string
  default     = "10.2.2" # Argo CD v3.4.6
}

variable "argocd_apps_chart_version" {
  description = "argo/argocd-apps chart version, which renders the root Applications."
  type        = string
  default     = "2.0.10"
}
