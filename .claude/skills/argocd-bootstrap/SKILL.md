---
name: argocd-bootstrap
description: Deploy Argo CD onto a Kubernetes cluster (GKE, EKS, or generic) for an organization, scaffold the GitOps repository that Argo CD manages itself from, and onboard new Applications into it. Use when asked to install Argo CD, bootstrap GitOps, set up an app-of-apps layout, or add an application to Argo CD.
---

# Argo CD bootstrap

Stand up a production-shaped Argo CD on a fresh cluster, give it a GitOps repository to
manage itself from, and onboard applications into it.

This skill carries **patterns, not instances**. Every example uses invented names
(`acme`, `my-team`, `my-service`). Never copy a hostname, org name, group name, registry,
project name, application name, or any secret value out of another organization's
cluster or repository into the output of this skill.

## Modes

Pick from what the user asked for. When unclear, ask.

| Mode | Trigger | Does |
| --- | --- | --- |
| `bootstrap` | "install Argo CD", "set up GitOps on this cluster" | Prerequisites → scaffold → Helm install → self-management → cluster registration |
| `scaffold` | "create the GitOps repo", "generate the layout" | Repository files only, no cluster access |
| `onboard` | "add app X to Argo CD" | One Application file (+ AppProject if missing) in an existing repo |

## Execution contract

Run the real commands, but checkpoint. Before every cluster write (`helm install`,
`helm upgrade`, `kubectl apply`) and before writing a file, show the rendered content or
the exact command and get approval. Never pipe a rendered manifest straight into
`kubectl apply` without showing it first.

Read-only commands (`kubectl get`, `helm template`, `helm diff`) need no checkpoint.

## Hard rules

1. **No secret values, ever.** Do not read, export, print, or copy a `Secret` from any
   cluster. Emit secret *names* and *required keys*, plus instructions for the operator
   to create them. See `references/07-credentials-and-secrets.md`.
2. **No cross-organization leakage.** Do not inspect another org's Argo CD to "copy the
   config". Use `templates/` only.
3. **Sanitize before done.** Run `scripts/sanitize-check.sh <output-dir>`. A non-zero exit
   is a blocker, not a warning.
4. **Pin versions.** Chart versions are pinned in `references/02-install.md`. Do not use
   floating `latest`.
5. **The repo comes first.** Argo CD's root Application points at a repository path that
   must already contain the install files, or the first sync wipes config. Scaffold and
   push before applying root Applications.

## Variable intake

Collect these once, up front, with `AskUserQuestion`. Never infer them from whatever
repository or kube-context happens to be open.

| Variable | Example | Used by |
| --- | --- | --- |
| `ORG_SLUG` | `acme` | labels, release names |
| `GIT_HOST` | `github.com` | repo credentials |
| `GIT_ORG` | `acme` | AppProject `sourceRepos` |
| `GITOPS_REPO_URL` | `https://github.com/acme/gitops.git` | root Applications |
| `GITOPS_REVISION` | `main` | root Applications |
| `BASE_DOMAIN` | `acme.example` | ingress hosts, annotation domain |
| `ARGOCD_HOST` | `argocd.acme.example` | ingress, `url` in `argocd-cm` |
| `ENVIRONMENTS` | `dev,staging,prod` | `argocd/apps/<env>/`, root apps |
| `INSTANCES` | `argocd` or `argocd`+`argocd-prod` | namespaces, instance config |
| `PLATFORM` | `gke` \| `eks` \| `generic` | ingress, IAM, registry |
| `INGRESS_CLASS` | `gce` \| `nginx` \| `alb` | ingress template |
| `TLS_MODE` | `managed-cert` \| `cert-manager` \| `passthrough` | ingress template |
| `OIDC_ISSUER` | `https://accounts.google.com` | `argocd-cm` |
| `OIDC_GROUPS_CLAIM` | `groups` | `argocd-cm` |
| `ADMIN_GROUP` | `platform-admins` | `argocd-rbac-cm` |
| `DEV_GROUP` | `developers` | `argocd-rbac-cm` |
| `REGISTRY` | `europe-docker.pkg.dev/acme-prod` | image updater, AppProject |
| `ENABLE_IMAGE_UPDATER` | yes/no | optional component |
| `ENABLE_NOTIFICATIONS` | default no | optional component |
| `HA` | yes/no | chart values |

Rendering: every file in `templates/` uses `{{VAR}}` placeholders matching the names
above. Substitute with `scripts/render.sh <template> KEY=VAL ...`, or inline with `sed`.
A leftover `{{` in output is a bug — `sanitize-check.sh` catches it.

## Order of work (`bootstrap` mode)

1. `references/01-prerequisites.md` — confirm every prerequisite before touching the cluster.
2. `scripts/preflight.sh` — verify context, versions, and that the namespace is free.
3. `references/05-gitops-repo-scaffold.md` — generate and **push** the GitOps repo.
4. `references/02-install.md` — Helm install, then root Applications for self-management.
5. Platform specifics: `references/03-platform-gke.md` or `references/04-platform-eks.md`.
6. `references/07-credentials-and-secrets.md` — repo credentials, OIDC secret, cluster registration.
7. `references/06-onboard-application.md` — prove the flow with one application.
8. `scripts/sanitize-check.sh` — gate.

`references/08-pitfalls.md` explains failures. Read it when something is stuck, and
append new failure modes to it as they are found.
