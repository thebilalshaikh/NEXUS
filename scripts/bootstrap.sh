#!/usr/bin/env bash
set -euo pipefail
env_name=${1:?local or eks}
repo=${2:?HTTPS URL of public GitHub repo}
case "$env_name" in local|eks) ;; *) exit 2;; esac
context=$(kubectl config current-context)
case "$env_name:$context" in local:k3d-nexus|eks:*cluster/nexus) ;; *) echo "Unexpected context $context"; exit 2;; esac
for ns in nexus monitoring argocd argo-rollouts; do
  kubectl create namespace "$ns" --dry-run=client -o yaml | kubectl apply -f -
done
if ! kubectl -n nexus get secret database >/dev/null 2>&1; then
  pw=$(openssl rand -hex 24)
  kubectl -n nexus create secret generic database --from-literal=password="$pw" --from-literal=url="postgresql://postgres:$pw@db/nexus"
fi
helm repo add argo https://argoproj.github.io/argo-helm --force-update
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts --force-update
helm repo add grafana https://grafana.github.io/helm-charts --force-update
helm repo update
kubectl apply --server-side -k 'https://github.com/nginx/nginx-gateway-fabric/config/crd/gateway-api/standard?ref=v2.2.2'
helm upgrade --install ngf oci://ghcr.io/nginx/charts/nginx-gateway-fabric --version 2.2.2 -n nginx-gateway --create-namespace --set nginx.service.type=ClusterIP --wait
helm upgrade --install argo-rollouts argo/argo-rollouts -n argo-rollouts -f helm/rollouts.yaml --wait
helm upgrade --install argocd argo/argo-cd -n argocd --wait
helm upgrade --install monitor prometheus-community/kube-prometheus-stack -n monitoring -f helm/monitor.yaml --wait --timeout 12m
helm upgrade --install loki grafana/loki --version 6.46.0 -n monitoring -f helm/loki.yaml --wait
helm upgrade --install alloy grafana/alloy -n monitoring -f helm/alloy.yaml --wait
kubectl -n monitoring create configmap nexus-dashboard --from-file=delivery.json=observability/dashboard.json --dry-run=client -o yaml | kubectl apply -f -
kubectl label -n monitoring configmap nexus-dashboard grafana_dashboard=1 --overwrite
if [[ $env_name == eks ]]; then
  kubectl -n kube-system create configmap amazon-vpc-cni --from-literal=enable-network-policy-controller=true --dry-run=client -o yaml | kubectl apply -f -
  kubectl apply -f terraform/storage-class.yaml
  helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/ --force-update
  helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --wait
fi
sed -e "s|REPO_URL|$repo|" -e "s|ENVIRONMENT|$env_name|" gitops/application.yaml | kubectl apply -f -
