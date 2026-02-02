#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

# Verify kubectl is working
verify_kubectl() {
    log_info "Verifying kubectl connection..."
    
    if ! command_exists kubectl; then
        log_error "kubectl is not installed"
        return 1
    fi
    
    if ! kubectl cluster-info >/dev/null 2>&1; then
        log_error "Cannot connect to Kubernetes cluster"
        log_info "Make sure your cluster is running and kubectl is configured"
        return 1
    fi
    
    log_success "kubectl connection verified"
}

# Check cluster nodes
check_nodes() {
    log_info "Checking cluster nodes..."
    
    local node_count=$(kubectl get nodes --no-headers | wc -l)
    log_info "Found $node_count node(s):"
    
    kubectl get nodes -o wide
    
    # Check if all nodes are ready
    local ready_nodes=$(kubectl get nodes --no-headers | grep -c " Ready " || true)
    if [ "$ready_nodes" -eq "$node_count" ]; then
        log_success "All nodes are ready"
    else
        log_warning "Some nodes are not ready"
        return 1
    fi
}

# Check system pods
check_system_pods() {
    log_info "Checking system pods..."
    
    # Check kube-system pods
    kubectl get pods -n kube-system
    
    # Check if all system pods are running
    local total_pods=$(kubectl get pods -n kube-system --no-headers | wc -l)
    local running_pods=$(kubectl get pods -n kube-system --no-headers | grep -c " Running " || true)
    
    log_info "System pods: $running_pods/$total_pods running"
    
    if [ "$running_pods" -eq "$total_pods" ]; then
        log_success "All system pods are running"
    else
        log_warning "Some system pods are not running"
        kubectl get pods -n kube-system | grep -v " Running "
        return 1
    fi
}

# Test basic functionality
test_basic_functionality() {
    log_info "Testing basic Kubernetes functionality..."
    
    # Create a test namespace
    kubectl create namespace test-verification --dry-run=client -o yaml | kubectl apply -f -
    
    # Create a test deployment
    log_info "Creating test deployment..."
    kubectl create deployment test-nginx --image=nginx:latest --namespace=test-verification
    
    # Wait for deployment to be ready
    log_info "Waiting for deployment to be ready..."
    kubectl wait --for=condition=available --timeout=300s deployment/test-nginx -n test-verification
    
    # Create a service
    kubectl expose deployment test-nginx --port=80 --namespace=test-verification
    
    # Verify the deployment
    local replicas=$(kubectl get deployment test-nginx -n test-verification -o jsonpath='{.status.readyReplicas}')
    if [ "$replicas" = "1" ]; then
        log_success "Test deployment is running successfully"
    else
        log_error "Test deployment failed"
        kubectl describe deployment test-nginx -n test-verification
        return 1
    fi
}

# Test storage functionality
test_storage() {
    log_info "Testing storage functionality..."
    
    # Get default storage class
    local default_sc=$(kubectl get storageclass -o jsonpath='{.items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")].metadata.name}' 2>/dev/null || echo "")
    
    if [ -z "$default_sc" ]; then
        log_warning "No default storage class found"
        log_info "Available storage classes:"
        kubectl get storageclass
        return 0
    fi
    
    log_info "Default storage class: $default_sc"
    
    # Create a test PVC
    cat << EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: test-pvc
  namespace: test-verification
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF

    # Wait for PVC to be bound
    log_info "Waiting for PVC to be bound..."
    kubectl wait --for=condition=bound pvc/test-pvc -n test-verification --timeout=60s
    
    log_success "Storage functionality verified"
}

# Test ingress controller
test_ingress() {
    log_info "Testing ingress controller..."
    
    # Check if ingress controller is installed
    local ingress_pods=$(kubectl get pods -n ingress-nginx --no-headers 2>/dev/null | wc -l || echo "0")
    
    if [ "$ingress_pods" -eq "0" ]; then
        log_warning "No ingress controller found in ingress-nginx namespace"
        # Check other common namespaces
        for ns in kube-system default; do
            local pods=$(kubectl get pods -n "$ns" | grep -i ingress || true)
            if [ -n "$pods" ]; then
                log_info "Found ingress-related pods in $ns namespace"
                echo "$pods"
            fi
        done
        return 0
    fi
    
    # Check ingress controller status
    kubectl get pods -n ingress-nginx
    
    local ready_ingress=$(kubectl get pods -n ingress-nginx --no-headers | grep -c " Running " || echo "0")
    if [ "$ready_ingress" -gt "0" ]; then
        log_success "Ingress controller is running"
    else
        log_warning "Ingress controller is not ready"
    fi
}

# Cleanup test resources
cleanup_test_resources() {
    log_info "Cleaning up test resources..."
    
    # Delete test namespace (this will delete all resources in it)
    kubectl delete namespace test-verification --ignore-not-found=true
    
    log_success "Test resources cleaned up"
}

# Display cluster summary
display_summary() {
    log_info "Cluster Summary:"
    echo "================================"
    echo "Kubernetes version: $(kubectl version --client | grep 'Client Version' | cut -d' ' -f3)"
    echo "Cluster nodes:"
    kubectl get nodes --no-headers | awk '{print "  - " $1 " (" $2 ")"}'
    echo "Namespaces:"
    kubectl get namespaces --no-headers | awk '{print "  - " $1}'
    echo "Storage classes:"
    kubectl get storageclass --no-headers | awk '{print "  - " $1}' || echo "  - None found"
    echo "================================"
}

# Main function
main() {
    log_info "Starting Kubernetes cluster verification..."
    
    # Run verification tests
    verify_kubectl || exit 1
    check_nodes || exit 1
    check_system_pods || exit 1
    test_basic_functionality || exit 1
    test_storage || true  # Don't fail if storage test fails
    test_ingress || true  # Don't fail if ingress test fails
    
    # Cleanup and summarize
    cleanup_test_resources
    display_summary
    
    log_success "Kubernetes cluster verification completed successfully!"
    log_info "Your cluster is ready for use!"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi