# Argo CD, installed by Terraform rather than by hand.
#
# Ownership split, matching normal practice:
#   Terraform  - the namespace, the Helm release, and the root Applications
#   Git        - argocd-cm, argocd-rbac-cm, AppProjects, Applications
#
# That boundary matters. Once root-install-argocd syncs, Argo CD's selfHeal
# owns those ConfigMaps. Any key set BOTH here (via Helm values) and there
# (via the repo) will flip back and forth on every reconcile, so
# values-argocd.yaml deliberately sets almost nothing.

locals {
  gitops_repo_url  = "https://github.com/gilenz/gitops.git"
  gitops_revision  = "main"
  argocd_namespace = "argocd"
}

resource "helm_release" "argocd" {
  name       = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argo-cd"
  version    = var.argocd_chart_version
  namespace  = local.argocd_namespace

  create_namespace = true

  values = [file("${path.module}/values-argocd.yaml")]

  # Wait for every pod to be Ready. On this cluster that is also the real test
  # that Cloud NAT works, since the images come from quay.io and ghcr.io.
  wait    = true
  timeout = 900

  # The cluster layer owns the fleet membership, the operator's gateway IAM and
  # the node pool. All three must exist before the gateway will carry a Helm
  # install: no membership means no endpoint, no gatewayAdmin means 403, and no
  # nodes means nothing to schedule onto.
  depends_on = [data.terraform_remote_state.cluster]
}

# The three root Applications, via the argocd-apps chart.
#
# Applying these as raw manifests would need the kubernetes provider and an
# Application CRD that does not exist until the chart above is installed -
# `kubernetes_manifest` resolves its schema at PLAN time, so it fails before
# the CRD is registered. The argocd-apps chart sidesteps that entirely: it is
# plain templating, with no CRD schema lookup.
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version
  namespace  = local.argocd_namespace

  values = [yamlencode({
    applications = {
      # Projects must exist before any Application referencing them, so this
      # one carries no dependency of its own and is listed first.
      root-appprojects-argocd = {
        namespace = local.argocd_namespace
        project   = "default"
        source = {
          repoURL        = local.gitops_repo_url
          path           = "argocd/appprojects"
          targetRevision = local.gitops_revision
          directory      = { recurse = true }
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.argocd_namespace
        }
        syncPolicy = {
          automated   = { prune = true, selfHeal = true }
          syncOptions = ["ServerSideApply=true", "ApplyOutOfSyncOnly=true"]
        }
      }

      # Hands Argo CD its own ConfigMaps. ServerSideApply because Helm wrote
      # them first and client-side apply fights the Helm-managed
      # last-applied-configuration annotation.
      root-install-argocd = {
        namespace = local.argocd_namespace
        project   = "default"
        source = {
          repoURL        = local.gitops_repo_url
          path           = "argocd/install/argocd"
          targetRevision = local.gitops_revision
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.argocd_namespace
        }
        syncPolicy = {
          automated = { prune = true, selfHeal = true }
          syncOptions = [
            "ServerSideApply=true",
            "ApplyOutOfSyncOnly=true",
            "RespectIgnoreDifferences=true",
          ]
        }
      }

      # The app-of-apps: creates every Application in argocd/apps/dev/.
      # allowEmpty false, or a directory that renders to nothing combined with
      # prune deletes every application at once.
      root-apps-dev = {
        namespace = local.argocd_namespace
        project   = "default"
        source = {
          repoURL        = local.gitops_repo_url
          path           = "argocd/apps/dev"
          targetRevision = local.gitops_revision
          directory      = { recurse = true }
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.argocd_namespace
        }
        syncPolicy = {
          automated   = { prune = true, selfHeal = true, allowEmpty = false }
          syncOptions = ["ServerSideApply=true", "ApplyOutOfSyncOnly=true"]
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
