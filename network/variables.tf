variable "project_id" {
  description = "GCP project to build into."
  type        = string
}

variable "region" {
  description = "Region for the subnet, router and NAT."
  type        = string
  default     = "us-central1"
}

variable "cluster_name" {
  description = "Prefix for the network resources belonging to this cluster."
  type        = string
  default     = "gke-dev"
}

variable "subnet_cidr" {
  description = "Primary range, for nodes."
  type        = string
  default     = "10.10.0.0/24"
}

variable "pods_cidr" {
  description = "Secondary range for pods. VPC-native, so these are real VPC addresses."
  type        = string
  default     = "10.20.0.0/16"
}

variable "services_cidr" {
  description = "Secondary range for Services."
  type        = string
  default     = "10.30.0.0/20"
}
