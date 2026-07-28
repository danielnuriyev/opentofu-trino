output "kubeconfig" {
  description = "Path to the Kind cluster kubeconfig (from opentofu-kind)"
  value       = local.kubeconfig
}

output "coordinator_url" {
  description = "Trino coordinator URL (in-cluster)"
  value       = "http://trino.trino.svc.cluster.local:8080"
}

output "coordinator_url_local" {
  description = "Trino coordinator URL (via port-forward to localhost:8085)"
  value       = "http://localhost:8085"
}

output "verify" {
  description = "Commands to verify Trino is running"
  value       = <<-EOT
    export KUBECONFIG=${local.kubeconfig}

    kubectl get pods -n trino
    kubectl port-forward -n trino svc/trino 8085:8080
    curl http://localhost:8085/v1/info
    curl -H 'X-Trino-User: test' --data 'SHOW CATALOGS' http://localhost:8085/v1/statement
    curl -H 'X-Trino-User: test' --data 'SELECT id, doc_key, metric_value FROM iceberg.cdc.events LIMIT 3' http://localhost:8085/v1/statement
  EOT
}
