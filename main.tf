terraform {
  required_version = ">= 1.12.5"

  backend "local" {
    path = ".terraform.tfstate"
  }

  required_providers {
    null = {
      source  = "hashicorp/null"
      version = "~> 3.3.0"
    }
  }
}

locals {
  kubeconfig = "${path.module}/../opentofu-kind/.kubeconfig"
}

resource "null_resource" "trino" {
  triggers = {
    manifest      = filemd5("${path.module}/trino.yaml")
    kubeconfig    = local.kubeconfig
    manifest_path = "${path.module}/trino.yaml"
  }

  provisioner "local-exec" {
    command = <<-EOT
      set -euo pipefail
      test -f "${local.kubeconfig}" || { echo "Kubeconfig not found. Run tofu apply in opentofu-kind first."; exit 1; }
      kubectl --kubeconfig="${local.kubeconfig}" get namespace minio >/dev/null || { echo "MinIO namespace not found. Run tofu apply in opentofu-minio first."; exit 1; }
      kubectl --kubeconfig="${local.kubeconfig}" get crd servicemonitors.monitoring.coreos.com >/dev/null || {
        echo "ServiceMonitor CRD not found. Run tofu apply in opentofu-monitoring first."
        exit 1
      }

      kubectl --kubeconfig="${local.kubeconfig}" wait --for=delete namespace/trino --timeout=120s 2>/dev/null || true
      kubectl --kubeconfig="${local.kubeconfig}" apply -f "${path.module}/trino.yaml"
      kubectl --kubeconfig="${local.kubeconfig}" wait --for=condition=ready pod -l app=trino -n trino --timeout=600s

      PF_PID=""
      trap 'if [ -n "$PF_PID" ]; then kill "$PF_PID" 2>/dev/null || true; fi' EXIT
      trino_ready=false
      for i in $(seq 1 30); do
        kubectl --kubeconfig="${local.kubeconfig}" port-forward -n trino svc/trino 8085:8080 >/tmp/trino-pf.log 2>&1 &
        PF_PID=$!
        for j in $(seq 1 10); do
          if curl -sf http://127.0.0.1:8085/v1/info >/dev/null; then
            echo "trino rest api ready"
            trino_ready=true
            break 2
          fi
          kill -0 "$PF_PID" 2>/dev/null || break
          sleep 1
        done
        kill "$PF_PID" 2>/dev/null || true
        wait "$PF_PID" 2>/dev/null || true
        PF_PID=""
        sleep 1
      done
      if [ "$trino_ready" != true ]; then
        echo "Trino REST API did not become ready"
        exit 1
      fi

      trino_targets_up=false
      for i in $(seq 1 48); do
        if kubectl --kubeconfig="${local.kubeconfig}" exec -n monitoring \
          prometheus-kube-prometheus-prometheus-0 -c prometheus -- \
          wget -qO- 'http://localhost:9090/api/v1/query?query=up{service="trino"}' 2>/dev/null \
          | grep -q '"value":\[.*,"1"\]'; then
          echo "trino prometheus target up"
          trino_targets_up=true
          break
        fi
        sleep 5
      done
      if [ "$trino_targets_up" != true ]; then
        echo "Trino Prometheus target did not become ready (check Prometheus targets UI)"
        exit 1
      fi
    EOT
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<-EOT
      kubectl --kubeconfig="${self.triggers.kubeconfig}" delete -f "${self.triggers.manifest_path}" --ignore-not-found --wait=false
    EOT
  }
}
