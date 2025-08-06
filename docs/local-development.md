# Local Development Guide

This guide helps you set up and run kagent with Alert Collector functionality in your local Kubernetes cluster.

## Prerequisites

- Kubernetes cluster (not kind - using your existing cluster)
- kubectl configured to access your cluster
- Docker installed and running
- Make installed
- Helm installed

## Quick Start

### 1. Set up your environment

```bash
# Set your kubeconfig path
export KUBECONFIG=/Users/lalitsomavarapha/kubeconfigs/shas.yaml

# Optionally set OpenAI API key for LLM analysis
export OPENAI_API_KEY=your-openai-api-key
```

### 2. Run the automated setup script

```bash
# From the kagent directory
./scripts/setup-local-dev.sh

# Or from the scripts directory
cd scripts
./setup-local-dev.sh
```

The script will:
- Verify your Kubernetes cluster connection
- Build all kagent components for Linux AMD64
- Deploy kagent with Alert Collector functionality integrated into the main controller
- Set up the necessary CRDs and RBAC

## Manual Setup

If you prefer to run the steps manually:

### 1. Build kagent

```bash
cd kagent
make build
```

### 2. Deploy to your cluster

```bash
# With OpenAI API key (recommended)
make helm-install-provider-local

# Without OpenAI API key (for testing)
make helm-install-provider-local
```

## Architecture

The Alert Collector is now **integrated into the main kagent controller** rather than being a separate deployment. This means:

- **Single Controller**: The main kagent controller handles both Agent CRDs and AlertCollector CRDs
- **Unified Deployment**: No separate Alert Collector deployment needed
- **Shared Resources**: Uses the same image, RBAC, and configuration as the main controller
- **Simplified Management**: One deployment to manage all functionality

## Testing Alert Collector

### 1. Create a test AlertCollector CR

```bash
kubectl apply -f examples/spire-alert-collector.yaml
```

### 2. Check the status

```bash
kubectl get alertcollectors -n kagent
kubectl describe alertcollector spire-alert-collector -n kagent
```

### 3. View controller logs

```bash
kubectl logs -n kagent deployment/kagent-controller -f
```

## Troubleshooting

### Common Issues

1. **Image Pull Errors**: Ensure images are built for `linux/amd64`
   ```bash
   make build
   make docker/push
   ```

2. **Database Errors**: The controller now handles AlertCollector CRDs without separate database initialization

3. **RBAC Issues**: The main controller has all necessary permissions for AlertCollector operations

### Debug Commands

```bash
# Check pod status
kubectl get pods -n kagent

# View controller logs
kubectl logs -n kagent deployment/kagent-controller -f

# Check CRD installation
kubectl get crd | grep kagent

# Verify AlertCollector CRD
kubectl get crd alertcollectors.kagent.dev
```

## Cleanup

To remove kagent from your cluster:

```bash
make helm-uninstall
```

Or manually:

```bash
helm uninstall kagent -n kagent
helm uninstall kagent-crds -n kagent
```

## Next Steps

- Create AlertCollector CRs to monitor your services
- Use the Alert Data Tool to analyze collected data
- Integrate with your chatbot for automated remediation 