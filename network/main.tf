# Custom-mode VPC. Auto mode would create a subnet in every region with ranges
# we do not control, which collides with the secondary ranges below.

resource "google_compute_network" "this" {
  name                    = "${var.cluster_name}-vpc"
  project                 = var.project_id
  auto_create_subnetworks = false

  # The project layer waits out API enablement; reading its output here makes
  # that wait a real dependency rather than a hope.
  depends_on = [data.terraform_remote_state.project]
}

resource "google_compute_subnetwork" "this" {
  name          = "${var.cluster_name}-subnet"
  project       = var.project_id
  region        = var.region
  network       = google_compute_network.this.id
  ip_cidr_range = var.subnet_cidr

  # Lets nodes reach *.googleapis.com and Artifact Registry without going
  # through NAT. Does NOT cover github.com or quay.io - that is what NAT is for.
  private_ip_google_access = true

  secondary_ip_range {
    range_name    = "pods"
    ip_cidr_range = var.pods_cidr
  }

  secondary_ip_range {
    range_name    = "services"
    ip_cidr_range = var.services_cidr
  }
}

# Cloud NAT is mandatory, not optional.
#
# Private nodes have no external IP and therefore no outbound internet. Without
# NAT: image pulls from quay.io and ghcr.io fail, and the Argo CD repo-server
# cannot clone from github.com. Private Google Access covers only Google's own
# endpoints, so the cluster comes up looking half-healthy, which is why this
# failure reads as a credentials problem rather than a networking one.

resource "google_compute_router" "this" {
  name    = "${var.cluster_name}-router"
  project = var.project_id
  region  = var.region
  network = google_compute_network.this.id
}

resource "google_compute_router_nat" "this" {
  name    = "${var.cluster_name}-nat"
  project = var.project_id
  region  = var.region
  router  = google_compute_router.this.name

  nat_ip_allocate_option = "AUTO_ONLY"

  # Must cover ALL ranges, not just the subnet primary. Pods egress using pod
  # IPs from the "pods" secondary range; scoping NAT to the primary range only
  # leaves every pod without internet while the nodes themselves have it.
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = false
    filter = "ERRORS_ONLY"
  }
}
