#!/bin/bash
set -euo pipefail

# Azure Disk CSI Driver Installation Script
# This script installs the Azure Disk CSI driver for persistent storage

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

CSI_VERSION="v1.29.2"
NAMESPACE="kube-system"

# Check if running on Azure or if Azure credentials are available
check_azure_environment() {
    log_info "Checking Azure environment and credentials..."
    
    # Check if running on Azure VM
    if curl -s -H Metadata:true "http://169.254.169.254/metadata/instance?api-version=2021-02-01" >/dev/null 2>&1; then
        log_success "Running on Azure VM - automatic authentication available"
        return 0
    fi
    
    # Check for Azure CLI
    if command_exists az; then
        if az account show >/dev/null 2>&1; then
            log_success "Azure CLI authenticated"
            return 0
        fi
    fi
    
    # Check for service principal environment variables
    if [[ -n "${AZURE_CLIENT_ID:-}" && -n "${AZURE_CLIENT_SECRET:-}" && -n "${AZURE_TENANT_ID:-}" && -n "${AZURE_SUBSCRIPTION_ID:-}" ]]; then
        log_success "Service principal credentials found in environment"
        return 0
    fi
    
    log_warning "Azure credentials not found. You'll need to configure authentication."
    log_info "Options:"
    log_info "1. Run on Azure VM with managed identity"
    log_info "2. Use Azure CLI: az login"
    log_info "3. Set environment variables: AZURE_CLIENT_ID, AZURE_CLIENT_SECRET, AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID"
    
    return 1
}

# Get Azure configuration
get_azure_config() {
    log_info "Gathering Azure configuration..."
    
    local subscription_id=""
    local resource_group=""
    local location=""
    local tenant_id=""
    
    if command_exists az && az account show >/dev/null 2>&1; then
        subscription_id=$(az account show --query id -o tsv 2>/dev/null || echo "")
        tenant_id=$(az account show --query tenantId -o tsv 2>/dev/null || echo "")
    fi
    
    # Try to get from environment variables
    subscription_id="${AZURE_SUBSCRIPTION_ID:-$subscription_id}"
    tenant_id="${AZURE_TENANT_ID:-$tenant_id}"
    resource_group="${AZURE_RESOURCE_GROUP:-""}"
    location="${AZURE_LOCATION:-eastus}"
    
    # If we still don't have required info, prompt user
    if [[ -z "$subscription_id" ]]; then
        read -p "Enter Azure Subscription ID: " subscription_id
    fi
    
    if [[ -z "$tenant_id" ]]; then
        read -p "Enter Azure Tenant ID: " tenant_id
    fi
    
    if [[ -z "$resource_group" ]]; then
        read -p "Enter Resource Group name (or leave empty for auto-detection): " resource_group
        if [[ -z "$resource_group" ]]; then
            resource_group="k8s-test-rg"
        fi
    fi
    
    # Export for use in other functions
    export AZURE_SUBSCRIPTION_ID="$subscription_id"
    export AZURE_TENANT_ID="$tenant_id"
    export AZURE_RESOURCE_GROUP="$resource_group"
    export AZURE_LOCATION="$location"
    
    log_info "Azure configuration:"
    log_info "  Subscription ID: $subscription_id"
    log_info "  Tenant ID: $tenant_id"
    log_info "  Resource Group: $resource_group"
    log_info "  Location: $location"
}

# Create Azure secret for CSI driver
create_azure_secret() {
    log_info "Creating Azure credentials secret..."
    
    local client_id="${AZURE_CLIENT_ID:-}"
    local client_secret="${AZURE_CLIENT_SECRET:-}"
    
    # If running on Azure VM, we can use managed identity
    if [[ -z "$client_id" || -z "$client_secret" ]]; then
        log_info "Using managed identity or Azure CLI credentials"
        client_id="msi"
        client_secret="msi"
    fi
    
    # Create cloud config
    cat > /tmp/azure.json << EOF
{
    "cloud": "AzurePublicCloud",
    "tenantId": "${AZURE_TENANT_ID}",
    "subscriptionId": "${AZURE_SUBSCRIPTION_ID}",
    "resourceGroup": "${AZURE_RESOURCE_GROUP}",
    "location": "${AZURE_LOCATION}",
    "vmType": "standard",
    "aadClientId": "${client_id}",
    "aadClientSecret": "${client_secret}",
    "useManagedIdentityExtension": true,
    "useInstanceMetadata": true
}
EOF
    
    # Create secret
    kubectl create secret generic azure-cloud-provider \
        --from-file=cloud-config=/tmp/azure.json \
        --namespace=${NAMESPACE} \
        --dry-run=client -o yaml | kubectl apply -f -
    
    # Cleanup temp file
    rm -f /tmp/azure.json
    
    log_success "Azure credentials secret created"
}

# Install Azure Disk CSI driver
install_csi_driver() {
    log_info "Installing Azure Disk CSI driver ${CSI_VERSION}..."
    
    # Install the CSI driver using the official manifest
    kubectl apply -f "https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/${CSI_VERSION}/deploy/csi-azuredisk-controller.yaml"
    kubectl apply -f "https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/${CSI_VERSION}/deploy/csi-azuredisk-node.yaml"
    kubectl apply -f "https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/${CSI_VERSION}/deploy/csi-azuredisk-driver.yaml"
    
    # Wait for the driver to be ready
    log_info "Waiting for CSI driver pods to be ready..."
    kubectl wait --for=condition=ready pod \
        --selector=app=csi-azuredisk-controller \
        --namespace=${NAMESPACE} \
        --timeout=300s
    
    kubectl wait --for=condition=ready pod \
        --selector=app=csi-azuredisk-node \
        --namespace=${NAMESPACE} \
        --timeout=300s
    
    log_success "Azure Disk CSI driver installed successfully"
}

# Create storage classes
create_storage_classes() {
    log_info "Creating Azure Disk storage classes..."
    
    # Apply storage class manifests
    kubectl apply -f "${SCRIPT_DIR}/../config/azure-storage-classes.yaml"
    
    # Set default storage class
    kubectl patch storageclass azure-disk-standard \
        -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
    
    log_success "Azure Disk storage classes created"
}

# Verify installation
verify_installation() {
    log_info "Verifying Azure Disk CSI driver installation..."
    
    # Check CSI driver pods
    log_info "CSI Driver pods:"
    kubectl get pods -n ${NAMESPACE} -l app=csi-azuredisk-controller
    kubectl get pods -n ${NAMESPACE} -l app=csi-azuredisk-node
    
    # Check storage classes
    log_info "Available storage classes:"
    kubectl get storageclass
    
    # Check CSI driver
    log_info "CSI drivers:"
    kubectl get csidrivers
    
    log_success "Verification completed"
}

# Create test PVC to validate functionality
test_azure_disk() {
    log_info "Testing Azure Disk functionality..."
    
    # Create test namespace
    kubectl create namespace azure-disk-test --dry-run=client -o yaml | kubectl apply -f -
    
    # Apply test manifests
    kubectl apply -f "${SCRIPT_DIR}/../samples/azure-disk-test.yaml"
    
    # Wait for PVC to be bound
    log_info "Waiting for test PVC to be bound..."
    kubectl wait --for=condition=bound pvc/azure-disk-test-pvc \
        --namespace=azure-disk-test \
        --timeout=300s
    
    # Wait for pod to be ready
    log_info "Waiting for test pod to be ready..."
    kubectl wait --for=condition=ready pod/azure-disk-test-pod \
        --namespace=azure-disk-test \
        --timeout=300s
    
    # Show results
    log_info "Test results:"
    kubectl get pvc -n azure-disk-test
    kubectl get pods -n azure-disk-test
    
    # Test writing and reading data
    kubectl exec -n azure-disk-test azure-disk-test-pod -- sh -c "echo 'Azure Disk CSI Test' > /mnt/azure/test.txt"
    local test_data=$(kubectl exec -n azure-disk-test azure-disk-test-pod -- cat /mnt/azure/test.txt)
    
    if [[ "$test_data" == "Azure Disk CSI Test" ]]; then
        log_success "Azure Disk write/read test passed"
    else
        log_error "Azure Disk write/read test failed"
        return 1
    fi
    
    log_success "Azure Disk functionality test completed successfully"
}

# Cleanup test resources
cleanup_test() {
    log_info "Cleaning up test resources..."
    kubectl delete namespace azure-disk-test --ignore-not-found=true
    log_success "Test resources cleaned up"
}

# Main installation function
main() {
    log_info "Starting Azure Disk CSI driver installation..."
    
    # Check prerequisites
    if ! kubectl cluster-info >/dev/null 2>&1; then
        log_error "Kubernetes cluster not accessible. Please ensure your cluster is running."
        exit 1
    fi
    
    # Check Azure environment
    if ! check_azure_environment; then
        log_warning "Proceeding with installation, but you may need to configure authentication later."
    fi
    
    # Get Azure configuration
    get_azure_config
    
    # Install components
    create_azure_secret
    install_csi_driver
    create_storage_classes
    
    # Verify installation
    verify_installation
    
    # Optional testing
    read -p "Do you want to run a functionality test? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        test_azure_disk
        echo
        read -p "Keep test resources for inspection? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            cleanup_test
        fi
    fi
    
    log_success "Azure Disk CSI driver installation completed!"
    log_info "You can now create PVCs using Azure Disk storage classes:"
    log_info "  - azure-disk-standard (Standard HDD)"
    log_info "  - azure-disk-premium (Premium SSD)"
    log_info "  - azure-disk-ultra (Ultra Disk)"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi