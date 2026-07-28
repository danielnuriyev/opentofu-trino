# Trino on Kind (OpenTofu)

Deploys [Trino](https://trino.io/) onto the Kind cluster created by [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind).

## What it does

- Creates a `trino` namespace on the Kind cluster
- Runs a single-node Trino 483 coordinator (`trinodb/trino:483`)
- Exposes the Trino HTTP API on port `8080` in-cluster (`localhost:8085` via port-forward)
- Exposes Trino JVM and query engine JMX metrics to Prometheus via `jmx-exporter` sidecar and a `ServiceMonitor` (requires [opentofu-monitoring](../opentofu-monitoring))
- Includes `tpch`, `memory`, and `iceberg` catalogs for local testing
- The `iceberg` catalog reads tables written by Flink to MinIO (`s3://warehouse/`)

## Prerequisites

- Kind cluster from [opentofu-kind](https://github.com/danielnuriyev/opentofu-kind) (`../opentofu-kind/.kubeconfig` must exist)
- [opentofu-minio](../opentofu-minio) for the Iceberg warehouse
- [opentofu-monitoring](../opentofu-monitoring) — Prometheus Operator (ServiceMonitor CRD)

Deploy monitoring before Trino if you want Prometheus scraping on first apply.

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
curl -H 'X-Trino-User: test' --data 'SELECT * FROM iceberg.default.events LIMIT 5' http://localhost:8085/v1/statement
```

Query pipeline events (after running `consume-flink` and `send` from [test](../test)):

```bash
cd ../test/python
uv run verify-trino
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
