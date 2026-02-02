#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

# Get service URLs based on cluster type
get_service_urls() {
    log_info "Getting service URLs for your cluster..."
    
    # Detect cluster type
    local context=$(kubectl config current-context 2>/dev/null || echo "")
    local cluster_type=""
    
    if [[ "$context" =~ kind.* ]]; then
        cluster_type="kind"
    elif [[ "$context" =~ minikube ]]; then
        cluster_type="minikube"
    elif systemctl is-active --quiet k3s 2>/dev/null; then
        cluster_type="k3s"
    else
        cluster_type="unknown"
    fi
    
    echo "================================"
    echo "Cluster Type: $cluster_type"
    echo "Current Context: $context"
    echo "================================"
    
    case $cluster_type in
        "kind")
            get_kind_urls
            ;;
        "minikube")
            get_minikube_urls
            ;;
        "k3s")
            get_k3s_urls
            ;;
        *)
            get_generic_urls
            ;;
    esac
}

# Get URLs for Kind cluster
get_kind_urls() {
    echo "Kind Cluster Access Information:"
    echo ""
    
    # Port forwards for services
    echo "Service Port Forwards (run these commands in separate terminals):"
    kubectl get services --all-namespaces -o wide | grep -v "ClusterIP.*<none>" | while read ns name type cluster_ip external_ip ports age selector; do
        if [ "$ns" != "NAMESPACE" ] && [ "$type" != "ClusterIP" ]; then
            echo "  kubectl port-forward service/$name $ports -n $ns"
        fi
    done
    
    echo ""
    echo "Ingress Access:"
    echo "  HTTP: http://localhost"
    echo "  HTTPS: https://localhost"
    
    # List ingresses
    local ingresses=$(kubectl get ingress --all-namespaces --no-headers 2>/dev/null | wc -l || echo "0")
    if [ "$ingresses" -gt "0" ]; then
        echo ""
        echo "Available Ingress Rules:"
        kubectl get ingress --all-namespaces
        echo ""
        echo "Add these entries to /etc/hosts for ingress access:"
        kubectl get ingress --all-namespaces -o jsonpath='{range .items[*]}{.spec.rules[*].host}{"\n"}{end}' 2>/dev/null | sort -u | while read host; do
            if [ -n "$host" ] && [ "$host" != "null" ]; then
                echo "  127.0.0.1 $host"
            fi
        done
    fi
}

# Get URLs for Minikube cluster
get_minikube_urls() {
    echo "Minikube Cluster Access Information:"
    echo ""
    
    local minikube_ip=$(minikube ip 2>/dev/null || echo "unavailable")
    echo "Minikube IP: $minikube_ip"
    echo ""
    
    # NodePort services
    echo "NodePort Services:"
    kubectl get services --all-namespaces | grep NodePort | while read ns name type cluster_ip external_ip ports age; do
        echo "  $ns/$name: http://$minikube_ip:$(echo $ports | cut -d: -f2 | cut -d/ -f1)"
    done
    
    echo ""
    echo "Service URLs (using minikube service command):"
    kubectl get services --all-namespaces | grep -v "ClusterIP.*<none>" | tail -n +2 | while read ns name type rest; do
        if [ "$type" != "ClusterIP" ]; then
            echo "  minikube service $name -n $ns --url"
        fi
    done
    
    echo ""
    echo "Ingress Access:"
    echo "  Use: minikube addons enable ingress"
    echo "  Then: minikube tunnel (in separate terminal)"
    
    # Dashboard
    echo ""
    echo "Kubernetes Dashboard:"
    echo "  minikube dashboard"
}

# Get URLs for K3s cluster
get_k3s_urls() {
    echo "K3s Cluster Access Information:"
    echo ""
    
    local node_ip=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null || echo "127.0.0.1")
    echo "Node IP: $node_ip"
    echo ""
    
    # NodePort services
    echo "NodePort Services:"
    kubectl get services --all-namespaces | grep NodePort | while read ns name type cluster_ip external_ip ports age; do
        local node_port=$(echo $ports | cut -d: -f2 | cut -d/ -f1)
        echo "  $ns/$name: http://$node_ip:$node_port"
    done
    
    echo ""
    echo "Ingress Access:"
    echo "  HTTP: http://localhost:30080"
    echo "  HTTPS: https://localhost:30443"
    echo "  or http://$node_ip:30080"
    
    # List ingresses
    local ingresses=$(kubectl get ingress --all-namespaces --no-headers 2>/dev/null | wc -l || echo "0")
    if [ "$ingresses" -gt "0" ]; then
        echo ""
        echo "Available Ingress Rules:"
        kubectl get ingress --all-namespaces
        echo ""
        echo "Add these entries to /etc/hosts for ingress access:"
        kubectl get ingress --all-namespaces -o jsonpath='{range .items[*]}{.spec.rules[*].host}{"\n"}{end}' 2>/dev/null | sort -u | while read host; do
            if [ -n "$host" ] && [ "$host" != "null" ]; then
                echo "  127.0.0.1 $host"
            fi
        done
    fi
}

# Get URLs for generic cluster
get_generic_urls() {
    echo "Generic Cluster Access Information:"
    echo ""
    
    echo "Available Services:"
    kubectl get services --all-namespaces
    
    echo ""
    echo "Port Forward Examples:"
    kubectl get services --all-namespaces --no-headers | while read ns name type cluster_ip external_ip ports age; do
        if [ "$ns" != "kube-system" ] && [ "$type" = "ClusterIP" ]; then
            local port=$(echo $ports | cut -d/ -f1 | cut -d, -f1)
            echo "  kubectl port-forward service/$name $port:$port -n $ns"
        fi
    done
    
    echo ""
    echo "LoadBalancer Services:"
    kubectl get services --all-namespaces | grep LoadBalancer
    
    echo ""
    echo "Ingress Resources:"
    kubectl get ingress --all-namespaces 2>/dev/null || echo "  No ingress resources found"
}

# Show useful kubectl commands
show_useful_commands() {
    echo ""
    echo "================================"
    echo "Useful Commands:"
    echo "================================"
    echo "Check cluster status:"
    echo "  kubectl get nodes"
    echo "  kubectl get pods --all-namespaces"
    echo ""
    echo "View services:"
    echo "  kubectl get services --all-namespaces"
    echo "  kubectl describe service <service-name> -n <namespace>"
    echo ""
    echo "Port forwarding:"
    echo "  kubectl port-forward service/<service> <local-port>:<service-port> -n <namespace>"
    echo "  kubectl port-forward pod/<pod> <local-port>:<pod-port> -n <namespace>"
    echo ""
    echo "Logs:"
    echo "  kubectl logs -f deployment/<deployment> -n <namespace>"
    echo "  kubectl logs -f service/<service> -n <namespace>"
    echo ""
    echo "Execute commands in pods:"
    echo "  kubectl exec -it pod/<pod> -n <namespace> -- /bin/bash"
    echo ""
    echo "Scale deployments:"
    echo "  kubectl scale deployment <deployment> --replicas=<number> -n <namespace>"
    echo "================================"
}

# Main function
main() {
    log_info "Retrieving service URLs and access information..."
    
    # Check if kubectl is working
    if ! kubectl cluster-info >/dev/null 2>&1; then
        log_error "Cannot connect to Kubernetes cluster"
        log_info "Make sure your cluster is running and kubectl is configured"
        exit 1
    fi
    
    # Get service information
    get_service_urls
    show_useful_commands
    
    log_success "Service URLs retrieved successfully!"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi