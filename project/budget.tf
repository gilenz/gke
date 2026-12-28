# Budget alert.
#
# The trial credit expires 90 days after signup and does not roll over, and
# Cloud NAT bills by the hour whether or not traffic flows. This is the cheapest
# possible guard against leaving the stack running and forgetting about it.
#
# Alerts email the billing account administrators. It does not cap spending -
# GCP has no hard spend cap - it only tells you.

resource "google_billing_budget" "this" {
  billing_account = var.billing_account
  display_name    = "${var.cluster_name} budget"

  budget_filter {
    projects = ["projects/${data.google_project.this.number}"]
  }

  amount {
    specified_amount {
      # Omitted on purpose: the budget currency must equal the billing
      # account's currency, and the API returns a bare 400 "invalid argument"
      # on a mismatch. Leaving it unset makes the API use the account currency.
      # This account is ILS, so var.budget_amount is in shekels, not dollars.
      units = tostring(var.budget_amount)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }

  threshold_rules {
    threshold_percent = 1.0
  }

  depends_on = [time_sleep.apis_ready]
}

data "google_project" "this" {
  project_id = var.project_id
}
