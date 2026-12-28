# Service APIs.
#
# disable_on_destroy = false throughout: disabling an API on destroy breaks the
# destroy ordering of anything still using it, and leaving an API enabled costs
# nothing.

locals {
  services = [
    "compute.googleapis.com",
    "container.googleapis.com",
    "artifactregistry.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",

    # Connect gateway needs all three of these, not just the first two.
    # gkeconnect is the agent-side API and is the one usually missed; without
    # it the membership registers but `get-credentials` returns a kubeconfig
    # that cannot authenticate.
    "gkehub.googleapis.com",
    "connectgateway.googleapis.com",
    "gkeconnect.googleapis.com",

    "cloudresourcemanager.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "billingbudgets.googleapis.com",
  ]
}

resource "google_project_service" "this" {
  for_each = toset(local.services)

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

# API enablement is eventually consistent. Creating a cluster seconds after
# enabling container.googleapis.com fails with a SERVICE_DISABLED error that
# succeeds on a retry, so wait it out once instead.
resource "time_sleep" "apis_ready" {
  depends_on      = [google_project_service.this]
  create_duration = "60s"
}
