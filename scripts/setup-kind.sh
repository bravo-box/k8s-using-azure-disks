#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

KIND_VERSION="v0.20.0"
CLUSTER_NAME="k8s-test"

# Install Kind if not present
install_kind() {
    if command_exists kind; then
        log_info "kind is already installed: $(kind version)"
        return
    fi

    log_info "Installing Kind ${KIND_VERSION}..."
    
    # Detect OS and architecture
    OS=$(uname -s | tr '[:upper:]' '[:lower:]')
    ARCH=$(uname -m)
    
    case $ARCH in
        x86_64) ARCH="amd64" ;;
        arm64|aarch64) ARCH="arm64" ;;
        *) log_error "Unsupported architecture: $ARCH"; exit 1 ;;
    esac

    curl -Lo ./kind "https://kind.sigs.k8s.io/dl/${KIND_VERSION}/kind-${OS}-${ARCH}"
    chmod +x ./kind
    sudo mv ./kind /usr/local/bin/kind
    
    log_success "Kind installed successfully"
}

# Create Kind cluster configuration
create_kind_config() {
    local config_file="${SCRIPT_DIR}/../config/kind-config.yaml"
    
    cat > "$config_file" << EOF
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
name: ${CLUSTER_NAME}
nodes:
- role: control-plane
  image: kindest/node:v1.28.0
  kubeadmConfigPatches:
  - |
    kind: InitConfiguration
    nodeRegistration:
      kubeletExtraArgs:
        node-labels: "ingress-ready=true"
  extraPortMappings:
  - containerPort: 80
    hostPort: 80
    protocol: TCP
  - containerPort: 443
    hostPort: 443
    protocol: TCP
- role: worker
  image: kindest/node:v1.28.0
- role: worker
  image: kindest/node:v1.28.0
networking:
  apiServerAddress: "127.0.0.1"
  apiServerPort: 6443
EOF

    log_info "Kind configuration created at $config_file"
}

# Create Kind cluster
create_kind_cluster() {
    local config_file="${SCRIPT_DIR}/../config/kind-config.yaml"
    
    # Check if cluster already exists
    if kind get clusters | grep -q "^${CLUSTER_NAME}$"; then
        log_warning "Kind cluster '${CLUSTER_NAME}' already exists"
        read -p "Do you want to delete and recreate it? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            kind delete cluster --name "${CLUSTER_NAME}"
        else
            log_info "Using existing cluster"
            return
        fi
    fi

    log_info "Creating Kind cluster..."
    kind create cluster --config="$config_file" --wait=300s
    
    log_success "Kind cluster created successfully"
}

# Install NGINX Ingress Controller
install_ingress() {
    log_info "Installing NGINX Ingress Controller..."
    
    kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
    
    # Wait for ingress controller to be ready
    log_info "Waiting for ingress controller to be ready..."
    kubectl wait --namespace ingress-nginx \
        --for=condition=ready pod \
        --selector=app.kubernetes.io/component=controller \
        --timeout=300s
    
    log_success "NGINX Ingress Controller installed successfully"
}

# Install MetalLB for LoadBalancer services
install_metallb() {
    log_info "Installing MetalLB..."
    
    kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.13.12/config/manifests/metallb-native.yaml
    
    # Wait for MetalLB to be ready
    kubectl wait --namespace metallb-system \
        --for=condition=ready pod \
        --selector=app=metallb \
        --timeout=300s
    
    # Configure MetalLB
    cat << EOF | kubectl apply -f -
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: example
  namespace: metallb-system
spec:
  addresses:
  - 172.19.255.200-172.19.255.250
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  name: empty
  namespace: metallb-system
EOF
    
    log_success "MetalLB installed successfully"
}

# Main function
main() {
    log_info "Starting Kind Kubernetes setup..."
    
    # Install prerequisites
    check_docker
    install_kubectl
    install_kind
    
    # Create cluster
    create_kind_config
    create_kind_cluster
    
    # Configure cluster
    install_ingress
    install_metallb
    
    # Set kubectl context
    kubectl cluster-info --context kind-${CLUSTER_NAME}
    
    log_success "Kind Kubernetes cluster setup completed!"
    log_info "Cluster name: ${CLUSTER_NAME}"
    log_info "Use 'kubectl get nodes' to verify the cluster"
    log_info "Use 'kind delete cluster --name ${CLUSTER_NAME}' to remove the cluster"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi