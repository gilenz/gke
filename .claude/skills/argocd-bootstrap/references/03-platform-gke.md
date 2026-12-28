# 3. GKE / GCP

## Workload Identity

Preferred over any static key. GKE must have Workload Identity enabled on the cluster and
on the node pool.

```bash
gcloud container clusters describe <cluster> --region <region> \
  --format='value(workloadIdentityConfig.workloadPool)'
```

Bind the Google service account to the Kubernetes service account that needs cloud access
(the repo-server for private Helm/OCI charts, Image Updater for Artifact Registry):

```bash
gcloud iam service-accounts add-iam-policy-binding \
  argocd@<PROJECT_ID>.iam.gserviceaccount.com \
  --role roles/iam.workloadIdentityUser \
  --member "serviceAccount:<PROJECT_ID>.svc.id.goog[argocd/argocd-repo-server]"
```

and annotate the KSA through Helm values:

```yaml
repoServer:
  serviceAccount:
    annotations:
      iam.gke.io/gcp-service-account: argocd@<PROJECT_ID>.iam.gserviceaccount.com
```

Argo CD core needs **no** GCP permissions. Only grant what a specific component needs:
`roles/artifactregistry.reader` for pulling charts or reading image tags.

## Artifact Registry

Images: the node service account normally has `artifactregistry.reader` already, so
workloads pull without a pull secret. Verify rather than assume — a cluster in a
different project than the registry does not.

Helm/OCI charts hosted in Artifact Registry: the repo-server needs a repository Secret of
`type: helm`, `enableOCI: "true"`. With Workload Identity the cleanest path is an access
token refreshed by a sidecar or an init credential helper; a long-lived JSON key is the
thing to avoid.

Image Updater: point `registries.conf` at the Artifact Registry host and use the
Workload-Identity-backed credentials rather than a static key:

```yaml
registries:
  - name: artifact-registry
    prefix: <REGION>-docker.pkg.dev
    api_url: https://<REGION>-docker.pkg.dev
    ping: true
    credentials: ext:/scripts/gcr-login.sh
    credsexpire: 30m
```

where the script returns `oauth2accesstoken:$(gcloud auth print-access-token)` using the
bound service account. Set `credsexpire` shorter than the token lifetime.

## Ingress

Two workable choices.

### GKE Ingress (`ingressClassName: gce`) + ManagedCertificate

Managed TLS, no cert-manager. Caveats that bite:

- The GCLB health check must hit a path that returns 200 on the **backend**. With
  `server.insecure: "true"` the server serves plain HTTP on 8080; declare a
  `BackendConfig` with `healthCheck.requestPath: /healthz` and `port: 8080` and reference
  it from the Service, or the backend stays UNHEALTHY and the LB returns 502.
- Provisioning a ManagedCertificate takes 15–60 minutes and requires the DNS record to
  already resolve to the LB IP. Create the DNS record first.
- gRPC: the Argo CD **CLI** speaks gRPC. GKE Ingress does not pass gRPC and HTTP on one
  backend cleanly, so either accept `argocd login --grpc-web`, or use ingress-nginx.

### ingress-nginx + cert-manager

More moving parts, fewer surprises. Supports gRPC via
`nginx.ingress.kubernetes.io/backend-protocol: "GRPC"` on a second Ingress for the gRPC
host, and issues TLS from a `ClusterIssuer` in minutes rather than an hour.

Choose ingress-nginx if the CLI matters; GKE Ingress if the UI is all that matters and
managed certs are preferred.

## OIDC with Google Workspace

Google's standard ID token has **no groups claim**. Options:

- Use Google as the IdP for login only, and do RBAC by email address
  (`g, person@acme.example, role:admin`). Works, does not scale.
- Use Dex (bundled with the chart) with the `google` connector and a service account that
  has Admin SDK directory read access, so Dex can fetch group membership and inject a
  `groups` claim. This is the usual answer for Workspace.
- Use a third-party IdP that emits groups natively.

Decide this during prerequisites, not after install — it changes the whole `argocd-cm`
OIDC block.

## Private clusters

A private GKE cluster has no outbound internet by default. The repo-server cannot clone
from the Git host and the updater cannot reach the registry. Provision Cloud NAT, or
configure `HTTPS_PROXY` on the repo-server. Symptom: clone timeouts that look like bad
credentials.

Also ensure the control plane's authorized networks allow whatever runs `kubectl` and
`helm` during the install.
