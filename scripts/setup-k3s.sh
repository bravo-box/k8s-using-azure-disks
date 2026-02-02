#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

K3S_VERSION="v1.28.4+k3s1"

# Install K3s
install_k3s() {
    if command_exists k3s; then
        log_info "k3s is already installed: $(k3s --version | head -1)"
        read -p "Do you want to reinstall K3s? (y/N): " -n 1 -r
        echo
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            log_info "Using existing K3s installation"
            return
        fi
    fi

    log_info "Installing K3s ${K3S_VERSION}..."
    
    # Install K3s with specific configuration
    curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION=${K3S_VERSION} sh -s - \
        --write-kubeconfig-mode 644 \
        --disable traefik \
        --disable servicelb \
        --node-name k3s-master
    
    # Wait for K3s to be ready
    log_info "Waiting for K3s to be ready..."
    sleep 10
    
    # Check if K3s is running
    sudo systemctl is-active --quiet k3s || {
        log_error "K3s failed to start"
        sudo journalctl -u k3s --no-pager --lines=20
        exit 1
    }
    
    log_success "K3s installed successfully"
}

# Configure kubectl for K3s
configure_kubectl() {
    log_info "Configuring kubectl for K3s..."
    
    # Copy K3s kubeconfig
    sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config 2>/dev/null || {
        mkdir -p ~/.kube
        sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
    }
    
    # Fix permissions
    sudo chown $(id -u):$(id -g) ~/.kube/config
    
    # Verify connection
    kubectl cluster-info
    
    log_success "kubectl configured for K3s"
}

# Install NGINX Ingress Controller
install_ingress() {
    log_info "Installing NGINX Ingress Controller..."
    
    # Install NGINX Ingress Controller
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.8.2/deploy/static/provider/baremetal/deploy.yaml
    
    # Wait for ingress controller to be ready
    log_info "Waiting for ingress controller to be ready..."
    kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=300s
    
    # Create NodePort service for ingress
    cat << EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: ingress-nginx-controller-nodeport
  namespace: ingress-nginx
spec:
  type: NodePort
  ports:
  - name: http
    port: 80
    targetPort: 80
    nodePort: 30080
  - name: https
    port: 443
    targetPort: 443
    nodePort: 30443
  selector:
    app.kubernetes.io/component: controller
    app.kubernetes.io/instance: ingress-nginx
    app.kubernetes.io/name: ingress-nginx
EOF
    
    log_success "NGINX Ingress Controller installed successfully"
}

# Install local storage provisioner
install_storage() {
    log_info "Installing local path storage provisioner..."
    
    # K3s comes with local-path provisioner, just verify it's running
    kubectl get storageclass local-path >/dev/null 2>&1 || {
        kubectl apply -f https://raw.githubusercontent.com/rancher/local-path-provisioner/v0.0.24/deploy/local-path-storage.yaml
    }
    
    # Set as default storage class
    kubectl patch storageclass local-path -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
    
    log_success "Storage provisioner configured"
}

# Display cluster information
display_info() {
    log_info "K3s cluster information:"
    echo "================================"
    echo "Cluster status: $(systemctl is-active k3s)"
    echo "Kubernetes version: $(kubectl version --client | grep 'Client Version' | cut -d' ' -f3)"
    echo "Kubeconfig: ~/.kube/config"
    echo "Ingress HTTP: http://localhost:30080"
    echo "Ingress HTTPS: https://localhost:30443"
    echo "Node IP: $(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')"
    echo "================================"
}

# Main function
main() {
    log_info "Starting K3s Kubernetes setup..."
    
    # Install prerequisites
    install_kubectl
    install_k3s
    
    # Configure cluster
    configure_kubectl
    install_ingress
    install_storage
    
    # Show information
    display_info
    
    log_success "K3s Kubernetes cluster setup completed!"
    log_info "Use 'sudo systemctl stop k3s' to stop the cluster"
    log_info "Use 'sudo /usr/local/bin/k3s-uninstall.sh' to remove K3s completely"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi