# 7. Credentials and secrets

Shapes and key names only. **No secret value ever appears in this skill, in the GitOps
repository, or in chat.** The operator creates these; this file says what to create.

## Rules

- Nothing in this file is committed to Git in plaintext.
- Do not print, echo, or `base64 -d` a secret to show that it worked. Verify by effect:
  the repository connects, the login succeeds.
- Rotate anything that was ever pasted into a terminal transcript or a ticket.

## Git repository credential

A **credential template** matches a URL prefix and covers every repository under it, so
new repositories need no new secret.

GitHub App (preferred):

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: git-creds
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repo-creds
stringData:
  type: git
  url: https://github.com/acme               # prefix, not a single repo
  githubAppID: "<app id>"
  githubAppInstallationID: "<installation id>"
  githubAppPrivateKey: |
    <PEM>
```

Alternatives: `password` (PAT) with `username`, or `sshPrivateKey` with an `ssh://` URL
for a per-repository deploy key.

Grant read-only on contents unless Image Updater writes back to Git.

Failure mode: `repository not found` almost always means the `url` prefix does not match
the Application's `repoURL` (http vs https, trailing slash, wrong org), not a bad key.

## OCI / Helm registry

```yaml
metadata:
  labels:
    argocd.argoproj.io/secret-type: repository
stringData:
  name: charts
  type: helm
  url: ghcr.io/acme          # no oci:// scheme here
  enableOCI: "true"
  username: <user>
  password: <token>
```

The AppProject's `sourceRepos` must also permit the URL — all four spellings, see
`05-gitops-repo-scaffold.md`.

## OIDC client secret

Keep it out of `argocd-cm`. Put it in `argocd-secret` and reference it:

```yaml
oidc.config: |
  name: SSO
  issuer: https://idp.acme.example
  clientID: $oidc-creds:client_id
  clientSecret: $oidc-creds:client_secret
  requestedScopes: [openid, profile, email, groups]
```

The `$secretname:key` form reads from any Secret labelled
`app.kubernetes.io/part-of: argocd` in the Argo CD namespace. That label is required, and
its absence produces an empty client ID rather than an error.

## Cluster registration

Created by `argocd cluster add`, or declaratively:

```yaml
metadata:
  labels:
    argocd.argoproj.io/secret-type: cluster
stringData:
  name: dev
  server: https://<api-server>
  config: |
    { "bearerToken": "<token>", "tlsClientConfig": { "caData": "<base64 ca>" } }
```

Prefer short-lived cloud IAM auth (GKE: Workload Identity + `execProviderConfig`;
EKS: IRSA) over a long-lived ServiceAccount token.

## Notifications

One Secret holding the Slack token or the webhook, referenced from
`argocd-notifications-cm` as `$slack-token`. Optional; leave notifications off until the
core install is stable.

## Managing these in Git

Three acceptable patterns:

| Pattern | Good for | Cost |
| --- | --- | --- |
| External Secrets Operator | an existing cloud secret manager | one more controller to run |
| Sealed Secrets | no cloud secret manager | the sealing key becomes critical state |
| SOPS + age/KMS | small teams, few secrets | decryption must exist in CI and locally |

Whichever is chosen, the Argo CD bootstrap credentials are a chicken-and-egg case: the
repository credential must exist before Argo CD can sync anything, so create that one
directly with `kubectl` and manage the rest through the chosen pattern.
