# 8. Pitfalls

Append new failure modes here as they are found. Each entry: symptom, cause, fix.

## Bootstrap

**Root Application syncs and config disappears.** The root Application pointed at a repo
path that did not yet contain the install files, and `prune: true` removed what Helm had
created. Push the repo before applying root Applications.

**ConfigMap changes revert within minutes.** `selfHeal` is doing its job — the repo now
owns that ConfigMap. Edit the repo, not the cluster. If Helm also sets the same key,
remove it from the Helm values so there is a single owner.

**Helm and Argo CD fight over the same object.** Use `ServerSideApply=true` on the root
Applications. Client-side apply conflicts with the Helm-managed
`kubectl.kubernetes.io/last-applied-configuration` annotation.

## Repositories

**`repository not found` / `authentication required`.** The `repo-creds` URL prefix does
not match the Application's `repoURL`. Compare them character by character: scheme,
trailing slash, organization case.

**Helm OCI dependency rejected as not permitted.** The AppProject `sourceRepos` is missing
one of the four OCI URL spellings. Add all four.

**Clone timeouts on a private cluster.** No egress. Cloud NAT / NAT gateway, or
`HTTPS_PROXY` on the repo-server. Reads like a credential failure; is not.

## Applications

**Application rejected: project does not exist.** AppProjects need
`argocd.argoproj.io/sync-wave: "-10"` so they are created before the Applications that
reference them.

**`destination` errors referencing an unknown cluster.** `destination.name` must match a
Secret labelled `argocd.argoproj.io/secret-type: cluster`. Do not set both `name` and
`server`.

**Stuck Progressing forever.** Usually a custom resource with no health check, or a CRD
applied in the same sync as a CR of that kind. Use sync waves to order CRDs first, or add
a resource health customization.

**Sync fails on a large CRD.** The annotation exceeds the 256 KB limit for client-side
apply. `ServerSideApply=true` on that Application.

**Everything in a namespace got deleted.** A rendered-empty chart plus `prune: true`.
Set `allowEmpty: false` on every Application.

## Image Updater

**The wrong image gets updated.** The write target was a Helm list index
(`images[0].tag`). Use a map key.

**Tags jump to something unintended.** No `allowTags` constraint, or a too-loose regexp.
Anchor it: `regexp:^dev-[0-9]+\.[0-9]+\.[0-9]+$`.

**Credential errors against the registry with correct permissions.** The `ext:` login
script is not executable — mount the ConfigMap with `defaultMode: 0755`. Or `credsexpire`
is longer than the token lifetime.

**ApplicationSet-generated apps flap.** The set controller reverts the updater's writes.
Add `ignoreApplicationDifferences` on `.spec.source.helm.parameters`.

## Access

**Login works, permissions are read-only.** The ID token has no groups claim, so the RBAC
`g,` lines match nothing. Decode the token (in a private context) and confirm the claim
exists; set `scopes: '[groups]'` in `argocd-rbac-cm`.

**502 from the GKE load balancer.** The backend health check points at the wrong port or
path. Add a `BackendConfig` with `requestPath: /healthz` on the server's port.

**The CLI cannot log in through the ingress.** gRPC is not being passed. Use
`--grpc-web`, or ingress-nginx with `backend-protocol: "GRPC"`.
