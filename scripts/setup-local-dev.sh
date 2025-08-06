#!/bin/bash

# Local Development Setup for Kagent with Alert Collector
# This script sets up kagent with Alert Collector for local development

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

# Function to print colored output
print_status() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Function to check prerequisites
check_prerequisites() {
    print_status "Checking prerequisites..."
    
    # Check if kubectl is installed
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl is not installed. Please install kubectl first."
        exit 1
    fi
    
    # Check if helm is installed
    if ! command -v helm &> /dev/null; then
        print_error "helm is not installed. Please install helm first."
        exit 1
    fi
    
    # Check if docker is installed
    if ! command -v docker &> /dev/null; then
        print_error "docker is not installed. Please install docker first."
        exit 1
    fi
    
    # Check if make is installed
    if ! command -v make &> /dev/null; then
        print_error "make is not installed. Please install make first."
        exit 1
    fi
    
    print_status "All prerequisites are satisfied."
}

# Function to set up kubeconfig
setup_kubeconfig() {
    print_status "Setting up kubeconfig..."
    
    if [ ! -f "$KUBECONFIG_PATH" ]; then
        print_error "Kubeconfig file not found at $KUBECONFIG_PATH"
        exit 1
    fi
    
    export KUBECONFIG="$KUBECONFIG_PATH"
    print_status "Kubeconfig set to: $KUBECONFIG_PATH"
    
    # Test cluster connectivity
    if ! kubectl cluster-info &> /dev/null; then
        print_error "Cannot connect to Kubernetes cluster. Please check your kubeconfig."
        exit 1
    fi
    
    print_status "Successfully connected to Kubernetes cluster."
}

# Function to check OpenAI API key
check_openai_key() {
    print_status "Checking OpenAI API key..."
    
    if [ -z "$OPENAI_API_KEY" ]; then
        print_warning "OPENAI_API_KEY environment variable is not set."
        print_warning "You can set it with: export OPENAI_API_KEY=your-api-key"
        print_warning "Continuing without OpenAI API key..."
    else
        print_status "OpenAI API key is set."
    fi
}

# Function to build kagent with Alert Collector
build_kagent() {
    print_status "Building kagent with Alert Collector..."
    
    # Change to kagent directory
    cd "$(dirname "$0")/.."
    
    # Verify we're in the right directory
    if [ ! -f "Makefile" ]; then
        print_error "Could not find Makefile. Current directory: $(pwd)"
        exit 1
    fi
    
    print_status "Working directory: $(pwd)"
    
    # Build all components for Linux AMD64
    make build
    
    print_status "Kagent build completed successfully."
}

# Function to deploy kagent with Alert Collector
deploy_kagent() {
    print_status "Deploying kagent with Alert Collector..."
    
    # Change to kagent directory
    cd "$(dirname "$0")/.."
    
    # Verify we're in the right directory
    if [ ! -f "Makefile" ]; then
        print_error "Could not find Makefile. Current directory: $(pwd)"
        exit 1
    fi
    
    print_status "Working directory: $(pwd)"
    
    # Show image tags for debugging
    print_status "Image tags:"
    echo "Controller: $(make -s build-img-versions | grep controller)"
    echo "UI: $(make -s build-img-versions | grep ui)"
    echo "App: $(make -s build-img-versions | grep app)"
    
    # Create namespace if it doesn't exist
    kubectl create namespace "$KAGENT_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
    
    # Deploy kagent with Alert Collector enabled
    if [ -n "$OPENAI_API_KEY" ]; then
        # Use the make target with OpenAI API key (for local cluster)
        # First retag images to ensure they exist
        make retag-docker-images
        # Push images to registry so they can be pulled by the cluster
        print_status "Pushing images to registry..."
        print_status "Pushing to: lr1-bd-harbor-registry.mip.storage.hpecorp.net/develop"
        make docker/push
        make helm-install-provider-local
    else
        # Deploy without OpenAI API key (for testing purposes)
        # First install CRDs
        helm upgrade --install kagent-crds helm/kagent-crds \
            --namespace "$KAGENT_NAMESPACE" \
            --create-namespace \
            --history-max 2 \
            --timeout 5m \
            --wait
        
        # Then install main chart with local images
        # Get image details from make
        CONTROLLER_IMG=$(make -s build-img-versions | grep controller | cut -d'=' -f2)
        UI_IMG=$(make -s build-img-versions | grep ui | cut -d'=' -f2)
        APP_IMG=$(make -s build-img-versions | grep app | cut -d'=' -f2)
        
        helm upgrade --install kagent helm/kagent \
            --namespace "$KAGENT_NAMESPACE" \
            --create-namespace \
            --history-max 2 \
            --timeout 5m \
            --wait \
            --set ui.service.type=LoadBalancer \
            --set controller.service.type=LoadBalancer \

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
    
    print_status "Kagent deployment completed."
}

# Function to verify deployment
verify_deployment() {
    print_status "Verifying deployment..."
    
    # Wait for pods to be ready
    print_status "Waiting for kagent pods to be ready..."
    kubectl wait --for=condition=Ready pod -l app.kubernetes.io/name=kagent -n "$KAGENT_NAMESPACE" --timeout=300s
    
    # Check if Alert Collector is enabled
    if kubectl get deployment -n "$KAGENT_NAMESPACE" -l app.kubernetes.io/component=alert-collector &> /dev/null; then
        print_status "Alert Collector deployment found."
        kubectl wait --for=condition=Ready pod -l app.kubernetes.io/component=alert-collector -n "$KAGENT_NAMESPACE" --timeout=300s
    else
        print_warning "Alert Collector deployment not found. Check if it's enabled in values.yaml"
    fi
    
    # Show deployment status
    print_status "Deployment status:"
    kubectl get pods -n "$KAGENT_NAMESPACE"
    
    # Show services
    print_status "Services:"
    kubectl get services -n "$KAGENT_NAMESPACE"
    
    # Show CRDs
    print_status "Custom Resource Definitions:"
    kubectl get crd | grep kagent.dev
}

# Function to show access information
show_access_info() {
    print_status "Access Information:"
    
    # Get service URLs
    UI_SERVICE=$(kubectl get service -n "$KAGENT_NAMESPACE" -l app.kubernetes.io/component=ui -o jsonpath='{.items[0].status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "N/A")
    CONTROLLER_SERVICE=$(kubectl get service -n "$KAGENT_NAMESPACE" -l app.kubernetes.io/component=controller -o jsonpath='{.items[0].status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "N/A")
    
    echo "UI Service: $UI_SERVICE"
    echo "Controller Service: $CONTROLLER_SERVICE"
    
    print_status "To access the UI, you may need to set up port forwarding:"
    echo "kubectl port-forward -n $KAGENT_NAMESPACE service/kagent-ui 8080:80"
    
    print_status "To check Alert Collector logs:"
    echo "kubectl logs -n $KAGENT_NAMESPACE -l app.kubernetes.io/component=alert-collector"
}

# Function to create test Alert Collector
create_test_alert_collector() {
    print_status "Creating test Alert Collector..."
    
    cat <<EOF | kubectl apply -f -
apiVersion: kagent.dev/v1alpha1
kind: AlertCollector
metadata:
  name: test-spire-alert
  namespace: $KAGENT_NAMESPACE
spec:
  targetService:
    name: spire-server
    namespace: spire-system
  collection:
    enabled: true
    timeout: "30s"
    includeLogs: true
    includeEvents: true
    includeMetrics: true
  analysis:
    enabled: true
    model: "gpt-3.5-turbo"
    timeout: "60s"
  storage:
    enabled: true
    size: "1Gi"
    retentionPeriod: "7d"
  triggers:
    - type: "pod_crash"
      enabled: true
      selector:
        app: spire-server
EOF
    
    print_status "Test Alert Collector created."
}

# Main execution
main() {
    print_status "Starting local development setup for Kagent with Alert Collector..."
    
    check_prerequisites
    setup_kubeconfig
    check_openai_key
    build_kagent
    deploy_kagent
    verify_deployment
    show_access_info
    
    print_status "Setup completed successfully!"
    print_status "You can now create AlertCollector resources to test the functionality."
    print_status "Example: kubectl apply -f examples/spire-alert-collector.yaml"
}

# Run main function
main "$@" 