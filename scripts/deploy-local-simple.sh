#!/bin/bash

# Simple Local Deployment for Kagent with Alert Collector
# This script deploys kagent using local images without requiring remote registry access

set -e

# Configuration
KUBECONFIG_PATH="/Users/lalitsomavarapha/kubeconfigs/shas.yaml"
KAGENT_NAMESPACE="kagent"
OPENAI_API_KEY="${OPENAI_API_KEY:-}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Set up kubeconfig
export KUBECONFIG="$KUBECONFIG_PATH"

# Change to kagent directory
cd "$(dirname "$0")/.."

# Verify we're in the right directory
if [ ! -f "Makefile" ]; then
    print_error "Could not find Makefile. Current directory: $(pwd)"
    exit 1
fi

print_status "Working directory: $(pwd)"

# Build images
print_status "Building kagent images..."
LOCALARCH=amd64 make build

# Create namespace
print_status "Creating namespace..."
kubectl create namespace "$KAGENT_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -

# Install CRDs
print_status "Installing CRDs..."
helm upgrade --install kagent-crds helm/kagent-crds \
    --namespace "$KAGENT_NAMESPACE" \
    --create-namespace \
    --history-max 2 \
    --timeout 5m \
    --wait

# Deploy kagent with Alert Collector
print_status "Deploying kagent with Alert Collector..."

if [ -n "$OPENAI_API_KEY" ]; then
    print_status "Deploying with OpenAI API key..."
    helm upgrade --install kagent helm/kagent \
        --namespace "$KAGENT_NAMESPACE" \
        --create-namespace \
        --history-max 2 \
        --timeout 5m \
        --wait \
        --set ui.service.type=LoadBalancer \
        --set controller.service.type=LoadBalancer \
        --set alertCollector.enabled=true \
        --set providers.openAI.apiKey="$OPENAI_API_KEY" \
        --set providers.default=openAI \
        --set ui.image.registry=ghcr.io \
        --set ui.image.repository=kagent-dev/kagent/ui \
        --set ui.image.tag=v0.4.5-14-g3022b24 \
        --set controller.image.registry=ghcr.io \
        --set controller.image.repository=kagent-dev/kagent/controller \
        --set controller.image.tag=v0.4.5-14-g3022b24 \
        --set engine.image.registry=ghcr.io \
        --set engine.image.repository=kagent-dev/kagent/app \
        --set engine.image.tag=v0.4.5-14-g3022b24 \
        --set alertCollector.image.registry=ghcr.io \
        --set alertCollector.image.repository=kagent-dev/kagent/controller \
        --set alertCollector.image.tag=v0.4.5-14-g3022b24
else
    print_status "Deploying without OpenAI API key (using ollama)..."
    helm upgrade --install kagent helm/kagent \
        --namespace "$KAGENT_NAMESPACE" \
        --create-namespace \
        --history-max 2 \
        --timeout 5m \
        --wait \
        --set ui.service.type=LoadBalancer \
        --set controller.service.type=LoadBalancer \
        --set alertCollector.enabled=true \
        --set providers.default=ollama \
        --set ui.image.registry=ghcr.io \
        --set ui.image.repository=kagent-dev/kagent/ui \
        --set ui.image.tag=v0.4.5-14-g3022b24 \
        --set controller.image.registry=ghcr.io \
        --set controller.image.repository=kagent-dev/kagent/controller \
        --set controller.image.tag=v0.4.5-14-g3022b24 \
        --set engine.image.registry=ghcr.io \
        --set engine.image.repository=kagent-dev/kagent/app \
        --set engine.image.tag=v0.4.5-14-g3022b24 \
        --set alertCollector.image.registry=ghcr.io \
        --set alertCollector.image.repository=kagent-dev/kagent/controller \
        --set alertCollector.image.tag=v0.4.5-14-g3022b24
fi

# Verify deployment
print_status "Verifying deployment..."
kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=kagent -n "$KAGENT_NAMESPACE" --timeout=300s

# Show status
print_status "Deployment status:"
kubectl get pods -n "$KAGENT_NAMESPACE"

print_status "Services:"
kubectl get services -n "$KAGENT_NAMESPACE"

print_status "CRDs:"
kubectl get crd | grep kagent.dev

print_status "Deployment completed successfully!"
print_status "To access the UI: kubectl port-forward -n $KAGENT_NAMESPACE service/kagent-ui 8080:80"
print_status "To check logs: kubectl logs -n $KAGENT_NAMESPACE -l app.kubernetes.io/component=alert-collector" 