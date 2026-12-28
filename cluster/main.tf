# Node service account.
#
# Never the default Compute Engine service account: that one carries project
# Editor, so a compromised pod with metadata access owns the project. This one
# gets only what a node genuinely needs.

resource "google_service_account" "node" {
  account_id   = "${var.cluster_name}-node"
  display_name = "GKE node pool service account"
  project      = var.project_id

  depends_on = [data.terraform_remote_state.project]
}

resource "google_project_iam_member" "node" {
  for_each = toset([
    "roles/logging.logWriter",
    "roles/monitoring.metricWriter",
    "roles/monitoring.viewer",
    "roles/stackdriver.resourceMetadata.writer",
    "roles/artifactregistry.reader",
  ])

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.node.email}"
}

resource "google_container_cluster" "this" {
  name     = var.cluster_name
  project  = var.project_id
  location = var.zone # bare zone = zonal cluster = free control plane

  network    = data.terraform_remote_state.network.outputs.network_id
  subnetwork = data.terraform_remote_state.network.outputs.subnetwork_id

  # The default node pool cannot be reconfigured after creation, so it is
  # created and immediately replaced by the managed pool below.
  remove_default_node_pool = true
  initial_node_count       = 1

  # The provider defaults this to true. This project is built to be destroyed,
  # and leaving it true makes `terraform destroy` fail while the cluster keeps
  # billing.
  deletion_protection = false

  networking_mode = "VPC_NATIVE"
  ip_allocation_policy {
    cluster_secondary_range_name  = data.terraform_remote_state.network.outputs.pods_range_name
    services_secondary_range_name = data.terraform_remote_state.network.outputs.services_range_name
  }

  private_cluster_config {
    enable_private_nodes    = true
    enable_private_endpoint = true
    master_ipv4_cidr_block  = var.master_cidr

    # Harmless here, and means the private endpoint stays reachable if we ever
    # connect from outside this region.
    master_global_access_config {
      enabled = true
    }
  }

  # Empty on purpose, and required.
  #
  # The GKE API rejects enable_private_endpoint = true unless authorized
  # networks is enabled. An empty block enables the feature with zero permitted
  # CIDRs, which is exactly what we want: the control plane is reachable only
  # from inside the VPC, and our kubectl arrives via the Connect gateway, which
  # is not a client CIDR and does not traverse this list.
  #
  # Do not add cidr_blocks here.
  master_authorized_networks_config {}

  workload_identity_config {
    workload_pool = "${var.project_id}.svc.id.goog"
  }

  # REGULAR keeps the cluster on 1.31+, which the Connect gateway requires for
  # `kubectl port-forward`. Do not move to a channel that could land below that.
  release_channel {
    channel = "REGULAR"
  }

  # SYSTEM_COMPONENTS only. Adding WORKLOADS ingests every container log line
  # into Cloud Logging and is the biggest surprise charge on a trial account.
  logging_config {
    enable_components = ["SYSTEM_COMPONENTS"]
  }

  monitoring_config {
    enable_components = ["SYSTEM_COMPONENTS"]
    managed_prometheus {
      enabled = false
    }
  }

  addons_config {
    # No ingress in this design, so no need for the GKE Ingress controller.
    http_load_balancing {
      disabled = true
    }
    gce_persistent_disk_csi_driver_config {
      enabled = true
    }
  }

  depends_on = [
    # The network layer owns Cloud NAT. Without NAT the nodes come up with no
    # egress at all, so image pulls and git clones both fail while the cluster
    # still reports healthy.
    data.terraform_remote_state.network,
    data.terraform_remote_state.project,
  ]
}

resource "google_container_node_pool" "primary" {
  name     = "primary"
  project  = var.project_id
  location = var.zone
  cluster  = google_container_cluster.this.name

  node_count = var.node_count

  node_config {
    machine_type = var.machine_type

    # Spot, not preemptible. Preemptible VMs are force-terminated at 24h;
    # Spot have no maximum lifetime. Setting both is an error.
    spot = true

    # The default is 100 GB per node, which doubles the disk bill for no
    # benefit on a cluster this size.
    disk_size_gb = 50
    disk_type    = "pd-balanced"
    image_type   = "COS_CONTAINERD"

    service_account = google_service_account.node.email

    # Current guidance: wide scope, narrow IAM. The service account above is
    # where access is actually constrained.
    oauth_scopes = ["https://www.googleapis.com/auth/cloud-platform"]

    # Required for Workload Identity, and blocks the legacy metadata server
    # path that lets any pod mint node credentials.
    workload_metadata_config {
      mode = "GKE_METADATA"
    }

    shielded_instance_config {
      enable_secure_boot          = true
      enable_integrity_monitoring = true
    }

    labels = {
      pool = "primary"
    }
  }

  management {
    auto_repair  = true
    auto_upgrade = true
  }

  lifecycle {
    ignore_changes = [node_config[0].labels]
  }
}
