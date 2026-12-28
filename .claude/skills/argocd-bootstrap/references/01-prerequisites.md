# 1. Prerequisites

Confirm every item before touching the cluster. Missing prerequisites are the most common
cause of a half-installed Argo CD that then has to be torn down.

## Cluster

- Kubernetes 1.27+ (Argo CD v3.x drops support for older APIs).
- Cluster-admin on the target cluster. Argo CD installs CRDs and ClusterRoles.
- Spare capacity: roughly 2 vCPU / 4 GiB for a non-HA install, 6 vCPU / 12 GiB for HA.
  The application controller is the memory-hungry component and scales with the number
  of managed resources, not the number of Applications.
- A decision on **where Argo CD lives**. Two shapes:
  - *In-cluster*: Argo CD runs in the cluster it deploys to. Simple, but each cluster
    needs its own Argo CD and its own SSO/ingress.
  - *Hub*: one cluster hosts Argo CD and deploys to the others over registered cluster
    credentials. Fewer installs, one UI, but the hub becomes a blast radius and needs
    network reach to every target API server. Prefer the hub shape once there is more
    than one environment cluster.

## One instance or two

The nonprod/prod split (two installs, separate namespaces, separate RBAC, separate
ingress hostnames) buys:
- A production change cannot be made by someone who only has nonprod access.
- Upgrading Argo CD itself can be rehearsed on nonprod first.

It costs double the operational surface, and the two instances drift unless every config
file is shared. Shareable config is why AppProject files in this skill omit
`metadata.namespace` (see `05-gitops-repo-scaffold.md`).

Start with one instance. Split when a production access boundary is actually required.

## Networking

- A DNS record for `ARGOCD_HOST` pointing at the ingress/load balancer.
- An ingress controller already installed and working, or a decision to use the cloud's
  native one (GKE Ingress, AWS ALB controller). Verify with an existing working Ingress
  before assuming.
- TLS: a managed certificate, a cert-manager `ClusterIssuer`, or a pre-provisioned secret.
  Do not plan to "add TLS later" — the OIDC redirect URI must be `https://` from the start.
- Egress from the cluster to the Git host and to the container registry. On a private
  cluster this means Cloud NAT / NAT gateway or a proxy. The repo-server is the component
  that needs it.

## Identity

- An OIDC application registered in the organization's IdP, with:
  - redirect URI `https://<ARGOCD_HOST>/auth/callback`
  - a **groups claim** in the ID token — without it, RBAC can only use individual users
  - the CLI redirect `http://localhost:8085/auth/callback` if `argocd login --sso` is wanted
- The group names that map to admin and to developer. Decide these before writing RBAC.
- A plan for the local `admin` account: keep it only until SSO works, then disable it.

## Git

- The GitOps repository created and empty-but-clonable (`GITOPS_REPO_URL`).
- A credential Argo CD can read it with. Prefer a **GitHub App** (or the equivalent
  server-side app) over a personal access token:
  - It is org-owned, so it survives the person who created it leaving.
  - It can be scoped to the org and granted read-only on contents.
  - Its token is short-lived and rotated automatically.
  - One credential template covering the whole org means new repositories need no new secret.
  A deploy key works for a single repository and is a reasonable fallback. A personal
  access token is a last resort.
- Write access for the credential **only** if Image Updater will write back to Git
  (`writeBackConfig.method: git`). Otherwise read-only.

## Registry

- Read access from the cluster to wherever images live.
- If Image Updater is in scope, it needs registry credentials too — on GKE via Workload
  Identity, on EKS via IRSA plus an ECR login helper. See the platform references.

## Checklist

```
[ ] kube-context points at the intended cluster  (kubectl config current-context)
[ ] cluster-admin confirmed                      (kubectl auth can-i '*' '*')
[ ] ingress controller working
[ ] DNS record for ARGOCD_HOST exists
[ ] TLS strategy chosen and its prerequisite created
[ ] OIDC app registered, groups claim verified
[ ] admin + developer group names known
[ ] GitOps repo exists and is reachable
[ ] Git credential created (App ID / installation ID / private key, or deploy key)
[ ] registry read access confirmed
[ ] instance count decided (one vs nonprod+prod)
```
