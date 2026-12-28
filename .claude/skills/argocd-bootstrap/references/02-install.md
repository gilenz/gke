# 2. Install

## Pinned versions

| Component | Chart | Chart version | App version |
| --- | --- | --- | --- |
| Argo CD | `argo/argo-cd` | `10.2.2` | `v3.4.6` |
| Image Updater (optional) | `argo/argocd-image-updater` | `1.2.4` | `v1.2.2` |

These are known-good together. To bump: read the chart's release notes for breaking
changes, run `helm template` with the new version and diff the rendered output against
the current one, upgrade nonprod first, and only then change the pin here.

```bash
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update argo
helm search repo argo/argo-cd --versions | head
```

## Step 1 — namespace and values

```bash
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
```

Render `templates/values-argocd.yaml.tmpl`. Review it with the user before installing.
The template already contains:

- `configs.cm.application.namespaceEnabled: "true"` — allows Applications in namespaces
  other than the Argo CD namespace, needed for any multi-tenant layout later.
- `configs.cm.exec.enabled: "false"` — the UI terminal is a remote-shell-into-prod button.
  Leave it off.
- `configs.params.server.insecure: "true"` — **only** correct when TLS terminates at the
  ingress. If the ingress speaks HTTPS to the backend, remove it.
- A `resource.exclusions` / `ignoreResourceUpdates` block (Endpoints, EndpointSlice,
  Lease, ReplicaSet and HPA churn annotations, Application notification annotations).
  This is pure watch-noise reduction; without it the controller burns CPU reconciling
  changes that never matter.

## Step 2 — install

```bash
helm install argocd argo/argo-cd \
  --version 10.2.2 \
  --namespace argocd \
  -f values-argocd.yaml
```

Verify before continuing:

```bash
kubectl -n argocd rollout status deploy/argocd-server --timeout=5m
kubectl -n argocd get pods
kubectl -n argocd get ingress
```

First login (delete this secret once SSO works):

```bash
kubectl -n argocd get secret argocd-initial-admin-secret \
  -o jsonpath='{.data.password}' | base64 -d
```

Do not paste that password into chat, a ticket, or a commit.

## Step 3 — repository credential

Argo CD cannot sync anything it cannot clone. Apply the credential **before** the root
Applications. Shapes and required keys are in `07-credentials-and-secrets.md`.

Verify:

```bash
kubectl -n argocd logs deploy/argocd-repo-server --tail=50
argocd repo list    # or the UI: Settings -> Repositories
```

## Step 4 — self-management (app-of-apps)

The GitOps repository must already contain `argocd/install/<instance>/` and
`argocd/appprojects/` and be pushed. Only then apply the root Applications; a root
Application pointed at an empty path will prune the config it was supposed to manage.

Two root Applications per instance, rendered from `templates/root-install.yaml.tmpl` and
`templates/root-appprojects.yaml.tmpl`:

- `root-install-<instance>` → `argocd/install/<instance>` — owns `argocd-cm`,
  `argocd-rbac-cm`, and optionally `argocd-notifications-cm`.
- `root-appprojects-<instance>` → `argocd/appprojects` — owns every AppProject.

Both use:

```yaml
syncPolicy:
  automated: { prune: true, selfHeal: true }
  syncOptions:
    - ServerSideApply=true
    - ApplyOutOfSyncOnly=true
    - RespectIgnoreDifferences=true
```

`ServerSideApply=true` matters: these objects are also written by Helm, and
client-side apply fights the Helm-managed `last-applied-configuration` annotation.

After this point, **stop editing ConfigMaps with kubectl**. Changes go through the repo.
A `helm upgrade` that rewrites `argocd-cm` will be reverted by selfHeal within minutes;
chart-level settings that overlap with repo-managed ConfigMaps must be removed from the
Helm values once the repo owns them.

Then one `root-apps-<env>` Application per environment, pointed at `argocd/apps/<env>`
with `directory.recurse: true`. Rendered from `templates/root-apps.yaml.tmpl`.

## Step 5 — register target clusters

Only needed in the hub shape. Applications reference a cluster by
`destination.name: <env>`, which resolves against a Secret labelled
`argocd.argoproj.io/secret-type: cluster`.

```bash
argocd cluster add <kube-context> --name dev
```

In-cluster deployments use `destination.server: https://kubernetes.default.svc` instead
and need no Secret. Do not mix `name` and `server` on one Application.

Verify: `argocd cluster list`.

## Step 6 — Image Updater (optional)

```bash
helm install argocd-image-updater argo/argocd-image-updater \
  --version 1.2.4 --namespace argocd -f values-image-updater.yaml
```

Pick one write-back mode and stay with it:

- `argocd` — patches the live Application. No commit, so Git is no longer the full truth,
  and the change is lost if the Application is recreated. Fine for dev.
- `git` — commits the new tag back to the GitOps repo. Needs a write credential, and the
  Application must tolerate the controller's own commits.

Restrict what it may promote with `allowTags` (a regexp) and an explicit
`updateStrategy`. An unbounded updater will happily roll a `latest` tag into production.

## Step 7 — lock down

```yaml
configs:
  cm:
    admin.enabled: "false"
```

Do this once SSO logins work and an admin group is mapped in RBAC, and delete
`argocd-initial-admin-secret`. Re-enabling it later is a one-line change, so there is no
reason to keep it as a backdoor.
