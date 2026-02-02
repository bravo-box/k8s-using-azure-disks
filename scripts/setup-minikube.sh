#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

MINIKUBE_VERSION="latest"
CLUSTER_NAME="minikube"

# Install Minikube if not present
install_minikube() {
    if command_exists minikube; then
        log_info "minikube is already installed: $(minikube version --short)"
        return
    fi

    log_info "Installing Minikube..."
    
    # Detect OS and architecture
    OS=$(uname -s | tr '[:upper:]' '[:lower:]')
    ARCH=$(uname -m)
    
    case $ARCH in
        x86_64) ARCH="amd64" ;;
        arm64|aarch64) ARCH="arm64" ;;
        *) log_error "Unsupported architecture: $ARCH"; exit 1 ;;
    esac

    curl -LO "https://storage.googleapis.com/minikube/releases/latest/minikube-${OS}-${ARCH}"
    chmod +x "minikube-${OS}-${ARCH}"
    sudo mv "minikube-${OS}-${ARCH}" /usr/local/bin/minikube
    
    log_success "Minikube installed successfully"
}

# Start Minikube cluster
start_minikube() {
    # Check if minikube is already running
    if minikube status >/dev/null 2>&1; then
        log_warning "Minikube is already running"
        read -p "Do you want to delete and recreate it? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            minikube delete
        else
            log_info "Using existing cluster"
            return
        fi
    fi

    log_info "Starting Minikube cluster..."
    
    # Start with specific configuration
    minikube start \
        --driver=docker \
        --cpus=2 \
        --memory=4096 \
        --disk-size=20gb \
        --kubernetes-version=v1.28.0 \
        --addons=ingress,dashboard,metrics-server,storage-provisioner
    
    log_success "Minikube cluster started successfully"
}

# Enable useful addons
enable_addons() {
    log_info "Enabling useful Minikube addons..."
    
    # Enable additional addons
    minikube addons enable ingress-dns
    minikube addons enable registry
    
    # List enabled addons
    log_info "Enabled addons:"
    minikube addons list | grep enabled
    
    log_success "Addons enabled successfully"
}

# Configure kubectl context
configure_kubectl() {
    log_info "Configuring kubectl context..."
    
    # Set kubectl context to minikube
    kubectl config use-context minikube
    
    # Verify connection
    kubectl cluster-info
    
    log_success "kubectl configured for Minikube"
}

# Display useful information
display_info() {
    log_info "Minikube cluster information:"
    echo "================================"
    echo "Cluster status: $(minikube status --format='{{.Host}}')"
    echo "Kubernetes version: $(kubectl version --client | grep 'Client Version' | cut -d' ' -f3)"
    echo "Dashboard URL: $(minikube dashboard --url 2>/dev/null &)"
    echo "Service tunnel: Run 'minikube tunnel' in a separate terminal for LoadBalancer services"
    echo "Docker environment: Run 'eval \$(minikube docker-env)' to use Minikube's Docker daemon"
    echo "================================"
}

# Main function
main() {
    log_info "Starting Minikube Kubernetes setup..."
    
    # Install prerequisites
    check_docker
    install_kubectl
    install_minikube
    
    # Start cluster
    start_minikube
    enable_addons
    configure_kubectl
    
    # Show information
    display_info
    
    log_success "Minikube Kubernetes cluster setup completed!"
    log_info "Use 'minikube dashboard' to access the web UI"
    log_info "Use 'minikube delete' to remove the cluster"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi