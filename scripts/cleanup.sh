#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

# Cleanup Kind cluster
cleanup_kind() {
    log_info "Cleaning up Kind clusters..."
    
    local clusters=$(kind get clusters 2>/dev/null || echo "")
    if [ -n "$clusters" ]; then
        for cluster in $clusters; do
            log_info "Deleting Kind cluster: $cluster"
            kind delete cluster --name "$cluster"
        done
        log_success "Kind clusters cleaned up"
    else
        log_info "No Kind clusters found"
    fi
}

# Cleanup Minikube
cleanup_minikube() {
    log_info "Cleaning up Minikube..."
    
    if command_exists minikube; then
        if minikube status >/dev/null 2>&1; then
            log_info "Stopping Minikube cluster"
            minikube stop
            minikube delete
            log_success "Minikube cluster cleaned up"
        else
            log_info "No active Minikube cluster found"
        fi
    else
        log_info "Minikube not installed"
    fi
}

# Cleanup K3s
cleanup_k3s() {
    log_info "Cleaning up K3s..."
    
    if systemctl is-active --quiet k3s 2>/dev/null; then
        log_info "Stopping K3s service"
        sudo systemctl stop k3s
        sudo systemctl disable k3s
    fi
    
    if [ -f /usr/local/bin/k3s-uninstall.sh ]; then
        log_info "Uninstalling K3s"
        sudo /usr/local/bin/k3s-uninstall.sh
        log_success "K3s uninstalled"
    else
        log_info "K3s not installed"
    fi
}

# Remove Docker containers and images
cleanup_docker() {
    log_info "Cleaning up Docker resources..."
    
    # Remove Kubernetes-related containers
    local k8s_containers=$(docker ps -a --filter "label=io.x-k8s.kind.cluster" --format "{{.ID}}" 2>/dev/null || echo "")
    if [ -n "$k8s_containers" ]; then
        log_info "Removing Kind containers"
        docker rm -f $k8s_containers
    fi
    
    # Remove unused images (optional)
    read -p "Do you want to remove unused Docker images? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        docker image prune -f
        log_success "Unused Docker images removed"
    fi
}

# Clean up kubectl config
cleanup_kubectl_config() {
    log_info "Cleaning up kubectl configuration..."
    
    # Backup current config
    if [ -f ~/.kube/config ]; then
        cp ~/.kube/config ~/.kube/config.backup.$(date +%Y%m%d_%H%M%S)
        log_info "kubectl config backed up"
    fi
    
    # Remove Kind contexts
    kubectl config get-contexts -o name | grep "kind-" | while read context; do
        kubectl config delete-context "$context" 2>/dev/null || true
    done
    
    # Remove Minikube context
    kubectl config delete-context minikube 2>/dev/null || true
    
    log_success "kubectl configuration cleaned up"
}

# Remove installed binaries (optional)
remove_binaries() {
    read -p "Do you want to remove installed Kubernetes tools? (y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        log_info "Removing installed binaries..."
        
        # Remove Kind
        if [ -f /usr/local/bin/kind ]; then
            sudo rm -f /usr/local/bin/kind
            log_info "Kind binary removed"
        fi
        
        # Remove Minikube
        if [ -f /usr/local/bin/minikube ]; then
            sudo rm -f /usr/local/bin/minikube
            log_info "Minikube binary removed"
        fi
        
        # Ask about kubectl
        read -p "Remove kubectl as well? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            if [ -f /usr/local/bin/kubectl ]; then
                sudo rm -f /usr/local/bin/kubectl
                log_info "kubectl binary removed"
            fi
        fi
        
        log_success "Binaries cleanup completed"
    fi
}

# Clean up project test resources
cleanup_test_resources() {
    log_info "Cleaning up any remaining test resources..."
    
    # Remove test namespaces if they exist
    for ns in test-verification samples demo; do
        kubectl delete namespace "$ns" --ignore-not-found=true 2>/dev/null || true
    done
    
    log_success "Test resources cleaned up"
}

# Main cleanup function
main() {
    log_info "Starting cleanup of Kubernetes environment..."
    
    # Clean up test resources first
    cleanup_test_resources || true
    
    # Clean up clusters
    cleanup_kind
    cleanup_minikube
    cleanup_k3s
    
    # Clean up kubectl config
    cleanup_kubectl_config || true
    
    # Clean up Docker resources
    cleanup_docker || true
    
    # Optionally remove binaries
    remove_binaries
    
    log_success "Kubernetes environment cleanup completed!"
    log_info "Note: Your original kubectl config was backed up if it existed"
}

# Confirmation prompt
confirm_cleanup() {
    echo "This will remove all Kubernetes clusters and configurations."
    echo "The following will be cleaned up:"
    echo "  - Kind clusters"
    echo "  - Minikube cluster"
    echo "  - K3s installation"
    echo "  - kubectl contexts"
    echo "  - Test resources"
    echo ""
    read -p "Are you sure you want to continue? (y/N): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Cleanup cancelled"
        exit 0
    fi
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    confirm_cleanup
    main "$@"
fi