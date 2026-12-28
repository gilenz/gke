# The GCS bucket holding Terraform state for the main stack.
#
# Deliberately a separate config with local state: a backend bucket cannot
# create itself. Apply this once, then point the root module's backend at it.

resource "google_storage_bucket" "state" {
  name     = var.state_bucket_name
  project  = var.project_id
  location = var.region

  # Versioning is the undo button. Every apply writes a new state generation,
  # so a bad apply can be rolled back by restoring the previous object.
  versioning {
    enabled = true
  }

  # No lifecycle rule deleting noncurrent versions: state history is small and
  # is the only recovery path if a state file is corrupted.

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  # Refuse to delete while state objects exist. Destroying this bucket by
  # accident would orphan every resource the main stack manages, leaving them
  # billing with nothing tracking them.
  force_destroy = false
}
