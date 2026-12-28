# gke

Terraform for a private GKE cluster running Argo CD. Built to be created and
destroyed on demand, so nothing here is prepaid.

Cluster desired state lives in <https://github.com/gilenz/gitops>.

## Layers

Five directories, each with its own Terraform state. They are applied bottom
up and destroyed top down.

| Layer | State prefix | Owns |
| --- | --- | --- |
| `bootstrap/` | local | the GCS bucket every other layer stores state in |
| `project/` | `gke/project` | service APIs, budget alert, Artifact Registry |
| `network/` | `gke/network` | VPC, subnet, Cloud Router, Cloud NAT |
| `cluster/` | `gke/cluster` | cluster, node pool, node service account, fleet membership, operator IAM |
| `argocd/` | `gke/argocd` | Argo CD Helm release and the three root Applications |

Each layer reads the one below with `data "terraform_remote_state"`. Those
outputs are an interface: rename one and the layer above fails with
`Unsupported attribute`.

Three reasons the split is worth the extra applies:

- **Images survive cluster rebuilds.** Artifact Registry is in `project/`, so
  destroying the cluster no longer deletes images you have to rebuild and push.
- **The helm provider stays contained.** It needs a reachable cluster to plan.
  With Argo CD isolated, a destroyed cluster breaks only `argocd/` - the other
  layers still plan.
- **Smaller blast radius.** A mistake in the Argo CD layer cannot propose
  destroying the VPC.

## Shape

- Zonal GKE Standard cluster in `us-central1-a`. Zonal, because that is what
  qualifies for the free control plane.
- Fully private: nodes have no external IP and the control plane has no public
  endpoint.
- 2x `e2-medium` Spot nodes.
- Cloud NAT for egress. Mandatory - without it nothing can pull an image or
  clone from GitHub.
- No ingress, no load balancer, no domain. The Argo CD UI is reached with
  `kubectl port-forward`.

Access is through the GKE Connect gateway rather than a bastion or a VPN.

## Build

```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project <project-id>

gcloud services enable serviceusage.googleapis.com \
                       cloudresourcemanager.googleapis.com \
                       storage.googleapis.com

cd bootstrap && terraform init && terraform apply   # state bucket, once ever
cd ../project && terraform init && terraform apply  # ~2 min
cd ../network && terraform init && terraform apply  # ~2 min
cd ../cluster && terraform init && terraform apply  # ~15 min
cd ../argocd  && terraform init && terraform apply  # ~5 min
```

Order is not optional. Each layer reads the state of the one before it, so
applying out of order fails with `outputs is object with no attributes`.

`terraform.tfvars` is gitignored. Variables with no default:

| Layer | Variable | Note |
| --- | --- | --- |
| `bootstrap/` | `state_bucket_name` | must be globally unique across all of GCP |
| `bootstrap/`, `project/`, `network/`, `cluster/`, `argocd/` | `project_id` | |
| `project/` | `billing_account` | `gcloud billing accounts list` |
| `cluster/` | `operator_email` | granted the fleet gateway roles, so it must be the account that runs kubectl |

`budget_amount` is in the billing account's own currency, not dollars - a
budget whose currency differs from the account's is rejected with a bare
HTTP 400.

Then, to get kubectl working:

```bash
gcloud container fleet memberships get-credentials gke-dev
kubectl get nodes
```

Use `fleet memberships get-credentials`, not `clusters get-credentials`. The
latter writes a kubeconfig pointing at the private endpoint IP, which is not
reachable from outside the VPC.

Requires `kubectl` >= 1.31 and the `gke-gcloud-auth-plugin` component. The
gateway proxies streaming verbs over WebSocket and rejects SPDY, so older
clients fail with `unable to upgrade connection: 400 Bad Request`.

## Argo CD

`argocd/` installs it:

- `helm_release.argocd` - the chart, pinned, using `values-argocd.yaml`
- `helm_release.argocd_apps` - the three root Applications, which point Argo CD
  at `gilenz/gitops`

The helm provider talks to the cluster through the Connect gateway, since the
control plane endpoint is private.

Ownership is split deliberately:

| Owner | What |
| --- | --- |
| Terraform | namespace, Helm release, root Applications |
| `gilenz/gitops` | `argocd-cm`, `argocd-rbac-cm`, AppProjects, Applications |

A key set in both places flips back and forth on every reconcile, because
Argo CD's `selfHeal` and Helm each believe they own it. `values-argocd.yaml`
therefore sets almost nothing.

UI:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n argocd port-forward svc/argocd-server 8080:443
```

<https://localhost:8080>, user `admin`. The certificate warning is expected -
argocd-server serves its own self-signed certificate because there is no
ingress terminating TLS. Gateway port-forward sessions drop after roughly
20-30 minutes; re-run the command.

## Cost

Roughly 230 ILS per month while running, nothing when destroyed. Cloud NAT is
about half of that and bills per hour whether or not traffic flows, so destroy
when you are not using it.

A budget alert is created at 750 ILS. It notifies only - GCP has no hard spend
cap.

## Destroy

Reverse order. Destroying a lower layer first orphans everything above it.

```bash
cd argocd  && terraform destroy
cd ../cluster && terraform destroy
cd ../network && terraform destroy
# project/ is usually worth keeping: it holds Artifact Registry, so leaving it
# means the images survive and do not have to be rebuilt and pushed again.
```

Then confirm nothing billable survived:

```bash
gcloud container clusters list
gcloud compute instances list
gcloud compute routers list
gcloud compute addresses list
gcloud container fleet memberships list
```

The state bucket in `bootstrap/` is never destroyed by any of these and has
`force_destroy = false`, so it refuses to delete while it holds state.
