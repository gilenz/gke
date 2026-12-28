output "argocd_namespace" {
  value = helm_release.argocd.namespace
}

output "argocd_chart_version" {
  value = helm_release.argocd.version
}

output "ui_port_forward" {
  description = "No ingress exists, so this is the only way to reach the UI."
  value       = "kubectl -n ${helm_release.argocd.namespace} port-forward svc/argocd-server 8080:443"
}

output "initial_admin_password_command" {
  description = <<-EOT
    Prints the generated admin password. Deliberately a command rather than a
    value: a Terraform output would write the password into state in plaintext
    and into every `terraform output` afterwards.
  EOT
  value       = "kubectl -n ${helm_release.argocd.namespace} get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d"
}
