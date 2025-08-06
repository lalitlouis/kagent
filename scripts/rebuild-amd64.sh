#!/bin/bash

# Rebuild and redeploy kagent with AMD64 architecture
# This script ensures all images are built for Linux AMD64

set -e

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

# Configuration
KUBECONFIG_PATH="/Users/lalitsomavarapha/kubeconfigs/shas.yaml"
KAGENT_NAMESPACE="kagent"

# Set up kubeconfig
export KUBECONFIG="$KUBECONFIG_PATH"

print_status "Starting AMD64 rebuild and redeploy..."

# Change to kagent directory
cd "$(dirname "$0")/.."

# Verify we're in the right directory
if [ ! -f "Makefile" ]; then
    print_error "Could not find Makefile. Current directory: $(pwd)"
    exit 1
fi

print_status "Working directory: $(pwd)"

# Clean up old images
print_status "Cleaning up old images..."
make clean

# Rebuild all images for AMD64
print_status "Building all images for Linux AMD64..."
make build

# Verify images were built
print_status "Verifying built images..."
docker images | grep kagent

# Push images to registry
print_status "Pushing images to registry..."
make docker/push

# Uninstall current deployment
print_status "Uninstalling current deployment..."
helm uninstall kagent -n kagent --wait || true
helm uninstall kagent-crds -n kagent --wait || true

# Wait a moment for cleanup
sleep 10

# Redeploy with new images
print_status "Redeploying with AMD64 images..."
if [ -n "$OPENAI_API_KEY" ]; then
    print_status "Using OpenAI API key for deployment..."
    make helm-install-provider-local
else
    print_status "Deploying without OpenAI API key..."
    # First install CRDs
    helm upgrade --install kagent-crds helm/kagent-crds \
        --namespace "$KAGENT_NAMESPACE" \
        --create-namespace \
        --history-max 2 \
        --timeout 5m \
        --wait
    
    # Then install main chart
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
        --set ui.image.registry=lr1-bd-harbor-registry.mip.storage.hpecorp.net/develop \
        --set ui.image.repository=kagent/ui \
        --set ui.image.tag=v0.4.5-14-g3022b24 \
        --set controller.image.registry=lr1-bd-harbor-registry.mip.storage.hpecorp.net/develop \
        --set controller.image.repository=kagent/controller \
        --set controller.image.tag=v0.4.5-14-g3022b24 \
        --set engine.image.registry=lr1-bd-harbor-registry.mip.storage.hpecorp.net/develop \
        --set engine.image.repository=kagent/app \
        --set engine.image.tag=v0.4.5-14-g3022b24 \
        --set alertCollector.image.registry=lr1-bd-harbor-registry.mip.storage.hpecorp.net/develop \
        --set alertCollector.image.repository=kagent/controller \
        --set alertCollector.image.tag=v0.4.5-14-g3022b24
fi

# Wait for deployment
print_status "Waiting for deployment to be ready..."
sleep 30

# Check deployment status
print_status "Checking deployment status..."
kubectl get pods -n "$KAGENT_NAMESPACE"

# Check for any remaining issues
print_status "Checking for any remaining issues..."
kubectl describe pods -n "$KAGENT_NAMESPACE" | grep -A 5 "Events:" || true

print_status "AMD64 rebuild and redeploy completed!"
print_status "If you still see issues, check the logs with:"
echo "kubectl logs -n $KAGENT_NAMESPACE -l app.kubernetes.io/name=kagent" 