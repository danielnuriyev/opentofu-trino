# Trino on Kind (OpenTofu)

Deploys [Trino](https://trino.io/) onto the Kind cluster created by [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind).

## What it does

- Creates a `trino` namespace on the Kind cluster
- Runs a single-node Trino 483 coordinator (`trinodb/trino:483`)
- Exposes the Trino HTTP API on port `8080` in-cluster (`localhost:8085` via port-forward)
- Includes `tpch` and `memory` catalogs for local testing

## Prerequisites

- Kind cluster from [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind) (`../opentofu-kind/.kubeconfig` must exist)

## Deploy

```bash
tofu init
tofu apply
```

## Verify

Check pods are running:

```bash
export KUBECONFIG=../opentofu-kind/.kubeconfig
kubectl get pods -n trino
```

Query Trino:

```bash
kubectl port-forward -n trino svc/trino 8085:8080
curl http://localhost:8085/v1/info
curl -H 'X-Trino-User: test' --data 'SHOW CATALOGS' http://localhost:8085/v1/statement
```

Expected `/v1/info` output includes `"nodeVersion"` with version `483`.

## Cleanup

```bash
tofu destroy   # removes Trino from the cluster
```

The Kind cluster is managed separately in [opentofu-kind](../opentofu-kind).

## Files

| File | Purpose |
|------|---------|
| `main.tf` | Trino deployment via kubectl |
| `trino.yaml` | Trino Kubernetes manifest |
| `outputs.tf` | Coordinator URL and verify commands |
