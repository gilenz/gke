# 4. EKS / AWS

Shorter than the GKE reference; the same shapes with AWS names.

## IRSA

The equivalent of Workload Identity. The cluster needs an OIDC provider associated:

```bash
eksctl utils associate-iam-oidc-provider --cluster <cluster> --approve
```

Annotate only the service accounts that need AWS access:

```yaml
repoServer:
  serviceAccount:
    annotations:
      eks.amazonaws.com/role-arn: arn:aws:iam::<ACCOUNT_ID>:role/<ROLE_NAME>
```

The role's trust policy must match the namespace and service account name exactly; a
mismatch shows up as `WebIdentityErr` in the pod logs, not as a permission error.

## ALB ingress

Requires the AWS Load Balancer Controller. Typical annotations:

```yaml
server:
  ingress:
    enabled: true
    ingressClassName: alb
    annotations:
      alb.ingress.kubernetes.io/scheme: internal          # or internet-facing
      alb.ingress.kubernetes.io/target-type: ip
      alb.ingress.kubernetes.io/listen-ports: '[{"HTTPS":443}]'
      alb.ingress.kubernetes.io/certificate-arn: <ACM_ARN>
      alb.ingress.kubernetes.io/healthcheck-path: /healthz
      alb.ingress.kubernetes.io/group.name: <shared-lb-group>
```

`group.name` lets several Ingresses share one ALB. Useful and cheap; it also means a
malformed annotation on one Ingress can break the shared listener.

Prefer `internal` plus VPN/private DNS unless the UI genuinely must be public.

## ECR

Nodes with the standard `AmazonEC2ContainerRegistryReadOnly` policy pull without a
pull secret. Cross-account pulls need a repository policy on the registry side.

Image Updater cannot use a static ECR password — the token expires every 12 hours. Use an
external credential script and let the updater re-run it:

```yaml
registries:
  - name: ECR
    prefix: <ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com
    api_url: https://<ACCOUNT_ID>.dkr.ecr.<REGION>.amazonaws.com
    ping: true
    credentials: ext:/scripts/ecr-login.sh
    credsexpire: 6h
```

The script prints `AWS:$(aws ecr get-login-password --region <REGION>)` and must be
mounted executable (a ConfigMap with `defaultMode: 0755`); without the exec bit the
updater reports a credential error that does not mention permissions.

Keep `credsexpire` comfortably under the token's 12-hour life.
