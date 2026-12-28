# 5. GitOps repository scaffold

The repository Argo CD manages itself from. Generate it, review it, push it, and only
then apply the root Applications.

## Layout

```
README.md                            what this repo is, how to add an app
argocd/
  HOWTO.md                           the onboarding runbook
  install/
    argocd/                          one dir per Argo CD instance
      argocd-cm.yaml
      argocd-rbac-cm.yaml
      argocd-notifications-cm.yaml   only if notifications are enabled
  appprojects/
    <team>.yaml                      one per team
  apps/
    dev/<app>.yaml                   one Application per file
    staging/<app>.yaml
    prod/<app>.yaml
.github/workflows/validate.yml       yamllint + kubeconform on PRs
.yamllint.yaml
```

One file per Application, named after the application, in the environment's directory.
`root-apps-<env>` recurses the directory, so adding a file is the whole onboarding step —
no index to update, no generator to re-run.

## Design decisions worth keeping

**AppProject files omit `metadata.namespace`.** The root Application supplies it. One
file then serves every Argo CD instance, which is the only practical way to keep a
nonprod/prod split from drifting. Pinning a namespace in the file breaks that.

**`sourceRepos` lists all four OCI URL spellings.**

```yaml
sourceRepos:
  - 'https://github.com/acme/*'
  - 'ghcr.io/acme'
  - 'ghcr.io/acme/*'
  - 'oci://ghcr.io/acme'
  - 'oci://ghcr.io/acme/*'
```

Argo CD passes the Helm dependency URL through a glob matcher, and whether the `oci://`
scheme and a trailing path are included has varied across versions. Listing all four
removes glob flavour as a variable. The symptom when it is wrong is a Helm dependency
rejected as not permitted in the project, which reads like a credentials problem.

**AppProjects carry `argocd.argoproj.io/sync-wave: "-10"`.** The project must exist before
any Application referencing it, otherwise the Application is rejected on first sync.

**Environment directories are environments, not customers.** If a deployment differs per
customer or per region, that belongs in the values file, or in a separate environment
directory only when it has its own cluster and its own promotion cadence. Directories
that encode a customer name tend to multiply.

## Validation workflow

Keep it generic — no organization-private actions:

```yaml
name: validate
on: [pull_request]
jobs:
  yaml:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - run: pipx install yamllint && yamllint .
      - run: |
          curl -sL https://github.com/yannh/kubeconform/releases/latest/download/kubeconform-linux-amd64.tar.gz \
            | tar xz kubeconform
          ./kubeconform -ignore-missing-schemas -summary \
            -schema-location default \
            -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
            argocd/
```

`-ignore-missing-schemas` alone silently passes a typo'd Argo CD CRD; the CRDs-catalog
schema location is what makes the check real.

## Push before applying

```bash
git -C <repo> add -A && git -C <repo> commit -m "Bootstrap Argo CD GitOps layout"
git -C <repo> push
```

Then, and only then, `02-install.md` step 4.
