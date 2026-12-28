# gke

Terraform for a private GKE cluster running Argo CD. Built to be created and
destroyed on demand, so nothing here is prepaid.

Desired state for the cluster lives in <https://github.com/gilenz/gitops>.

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

cd bootstrap && terraform init && terraform apply   # state bucket, once
cd ..          && terraform init && terraform apply # ~15 min
```

`terraform.tfvars` is gitignored. Three variables have no default:

| Variable | Note |
| --- | --- |
| `project_id` | |
| `operator_email` | granted the fleet gateway roles, so it must be the account that runs kubectl |
| `billing_account` | `gcloud billing accounts list` |

`bootstrap/` additionally needs `state_bucket_name`, which must be globally
unique across all of GCP.

Everything else defaults in `variables.tf`. One to know about: `budget_amount`
is in the billing account's own currency, not dollars - a budget whose currency
differs from the account's is rejected with a bare HTTP 400.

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

Installed by hand with Helm, not by Terraform, so that the cluster and the
software on it have separate lifecycles:

```bash
helm repo add argo https://argoproj.github.io/argo-helm && helm repo update
# --create-namespace: helm does not create the namespace on its own and the
# install fails without it.
helm install argocd argo/argo-cd --version 10.2.2 -n argocd --create-namespace \
  -f values-argocd.yaml --wait

kubectl apply -f <gitops>/argocd/root-appprojects-argocd.yaml
kubectl apply -f <gitops>/argocd/root-install-argocd.yaml \
              -f <gitops>/argocd/root-apps-dev.yaml
```

AppProjects first: an Application referencing a project that does not exist yet
is rejected on first sync.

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
the stack when you are not using it.

A budget alert is created at 750 ILS. It notifies only - GCP has no hard spend
cap.

## Destroy

```bash
terraform destroy

gcloud container clusters list
gcloud compute instances list
gcloud compute routers list
gcloud compute addresses list
gcloud container fleet memberships list
```

All five should come back empty. Argo CD needs no separate cleanup; it lives
inside the cluster.

The state bucket in `bootstrap/` is deliberately not destroyed by that command
and has `force_destroy = false`, so it refuses to delete while it holds state.
