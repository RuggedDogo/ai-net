# Kubernetes NetworkPolicy manifests

These manifests restrict pod-to-pod and pod-to-external traffic in the `ai-net`
namespace to explicitly declared paths. They are designed to be applied in
order: `default-deny.yaml` first (so all traffic is blocked by default), then
the per-workload policies that punch holes through it.

## Files

| File                | Workload        | Ingress from                                         | Egress to                                                                   |
| ------------------- | --------------- | ---------------------------------------------------- | --------------------------------------------------------------------------- |
| `default-deny.yaml` | _all pods_      | _none_                                               | _none_                                                                      |
| `frontend.yaml`     | `app: frontend` | `ingress-nginx` namespace (port 5173)                | backend:3000, DNS                                                           |
| `backend.yaml`      | `app: backend`  | frontend pods, `ingress-nginx` namespace (port 3000) | postgres:5432, redis:6379, DNS, HTTPS external (Stellar Horizon, Venice AI) |
| `database.yaml`     | `app: postgres` | backend pods (port 5432)                             | DNS                                                                         |
| `redis.yaml`        | `app: redis`    | backend pods (port 6379)                             | DNS                                                                         |

## Applying the policies

```bash
kubectl apply -f infra/k8s/network-policies/default-deny.yaml
kubectl apply -f infra/k8s/network-policies/
```

The `default-deny.yaml` must exist before the others so that the allow rules
are additive — Kubernetes merges NetworkPolicy rules with a logical OR, so
having the deny-all first does not block the specific allow rules.

## External egress note

The backend policy currently uses `ipBlock cidr: 0.0.0.0/0` (excluding
RFC-1918 ranges) on port 443 to reach Stellar Horizon and Venice AI.
Kubernetes NetworkPolicy does not support egress filtering by DNS hostname.
In production, replace the broad CIDR with the specific IP blocks published
by Stellar (`horizon.stellar.org`) and Venice AI (`api.venice.ai`) once those
are confirmed stable, and narrow the `except` list to match.

## CI validation

Manifests in this directory are validated by **kube-linter** on every pull
request that touches `infra/k8s/**`. See `.github/workflows/kube-linter.yml`
and `.kube-linter.yaml` at the repository root.
