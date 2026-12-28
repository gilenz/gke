# Fleet membership, which is what makes the Connect gateway work.
#
# With a fully private endpoint there is no public control plane address to
# talk to. The gateway gives Google a path in, authenticated by our IAM
# identity, and proxies kubectl through it. No bastion, no VPN.

resource "google_gke_hub_membership" "this" {
  provider      = google
  membership_id = var.cluster_name
  project       = var.project_id
  location      = "global"

  endpoint {
    gke_cluster {
      resource_link = "//container.googleapis.com/${google_container_cluster.this.id}"
    }
  }

  # Workload-Identity-based membership. Without this block the older Connect
  # agent model is used, which needs a long-lived service account key.
  authority {
    issuer = "https://container.googleapis.com/v1/${google_container_cluster.this.id}"
  }

  # The Connect agent runs as a pod, so it needs nodes to schedule onto.
  depends_on = [google_container_node_pool.primary]
}

# IAM for the human running kubectl.
resource "google_project_iam_member" "operator" {
  for_each = toset([
    # gatewayAdmin is the only predefined role carrying gkehub.gateway.stream,
    # which is what `kubectl port-forward`, `exec` and `logs -f` need.
    # gatewayEditor looks sufficient and is not.
    "roles/gkehub.gatewayAdmin",

    # List memberships and fetch credentials.
    "roles/gkehub.viewer",

    # Maps to cluster-admin RBAC inside the cluster.
    "roles/container.admin",

    # Gateway API calls are billed to this project.
    "roles/serviceusage.serviceUsageConsumer",
  ])

  project = var.project_id
  role    = each.value
  member  = "user:${var.operator_email}"

  depends_on = [data.terraform_remote_state.project]
}
