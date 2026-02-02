#!/bin/bash
set -euo pipefail

# Source common functions
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${SCRIPT_DIR}/install-tools.sh"

# Deploy sample nginx application
deploy_nginx() {
    log_info "Deploying sample NGINX application..."
    
    # Create namespace
    kubectl create namespace samples --dry-run=client -o yaml | kubectl apply -f -
    
    # Deploy nginx
    cat << EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sample-nginx
  namespace: samples
spec:
  replicas: 3
  selector:
    matchLabels:
      app: sample-nginx
  template:
    metadata:
      labels:
        app: sample-nginx
    spec:
      containers:
      - name: nginx
        image: nginx:1.21
        ports:
        - containerPort: 80
        resources:
          requests:
            memory: "64Mi"
            cpu: "50m"
          limits:
            memory: "128Mi"
            cpu: "100m"
---
apiVersion: v1
kind: Service
metadata:
  name: sample-nginx-service
  namespace: samples
spec:
  selector:
    app: sample-nginx
  ports:
    - port: 80
      targetPort: 80
  type: ClusterIP
EOF

    # Wait for deployment
    kubectl wait --for=condition=available --timeout=300s deployment/sample-nginx -n samples
    log_success "NGINX application deployed"
}

# Deploy sample application with ingress
deploy_app_with_ingress() {
    log_info "Deploying application with ingress..."
    
    # Create a simple web app
    cat << EOF | kubectl apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sample-app
  namespace: samples
spec:
  replicas: 2
  selector:
    matchLabels:
      app: sample-app
  template:
    metadata:
      labels:
        app: sample-app
    spec:
      containers:
      - name: app
        image: httpd:2.4
        ports:
        - containerPort: 80
        volumeMounts:
        - name: content
          mountPath: /usr/local/apache2/htdocs
      volumes:
      - name: content
        configMap:
          name: sample-app-content
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: sample-app-content
  namespace: samples
data:
  index.html: |
    <!DOCTYPE html>
    <html>
    <head>
        <title>Sample K8s Application</title>
        <style>
            body { font-family: Arial, sans-serif; text-align: center; margin-top: 50px; }
            .container { max-width: 600px; margin: 0 auto; }
            .success { color: #4CAF50; }
        </style>
    </head>
    <body>
        <div class="container">
            <h1 class="success">🎉 Kubernetes is Working!</h1>
            <p>This is a sample application running on your Kubernetes cluster.</p>
            <p>Hostname: <code id="hostname">Loading...</code></p>
            <p>Timestamp: <code id="timestamp"></code></p>
        </div>
        <script>
            document.getElementById('timestamp').textContent = new Date().toISOString();
            fetch('/api/hostname').then(r => r.text()).then(h => {
                document.getElementById('hostname').textContent = h;
            }).catch(() => {
                document.getElementById('hostname').textContent = window.location.hostname;
            });
        </script>
    </body>
    </html>
---
apiVersion: v1
kind: Service
metadata:
  name: sample-app-service
  namespace: samples
spec:
  selector:
    app: sample-app
  ports:
    - port: 80
      targetPort: 80
  type: ClusterIP
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: sample-app-ingress
  namespace: samples
  annotations:
    kubernetes.io/ingress.class: nginx
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  rules:
  - host: sample-app.local
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: sample-app-service
            port:
              number: 80
EOF

    # Wait for deployment
    kubectl wait --for=condition=available --timeout=300s deployment/sample-app -n samples
    log_success "Sample application with ingress deployed"
}

# Deploy persistent volume example
deploy_pv_example() {
    log_info "Deploying persistent volume example..."
    
    cat << EOF | kubectl apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: sample-pvc
  namespace: samples
spec:
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sample-storage-app
  namespace: samples
spec:
  replicas: 1
  selector:
    matchLabels:
      app: sample-storage-app
  template:
    metadata:
      labels:
        app: sample-storage-app
    spec:
      containers:
      - name: app
        image: busybox
        command: ['sh', '-c', 'while true; do echo "$(date): Hello from $(hostname)" >> /data/log.txt; sleep 30; done']
        volumeMounts:
        - name: data
          mountPath: /data
      volumes:
      - name: data
        persistentVolumeClaim:
          claimName: sample-pvc
EOF

    # Wait for PVC to be bound
    kubectl wait --for=condition=bound pvc/sample-pvc -n samples --timeout=60s
    log_success "Persistent volume example deployed"
}

# Deploy monitoring example
deploy_monitoring() {
    log_info "Deploying simple monitoring example..."
    
    cat << EOF | kubectl apply -f -
apiVersion: v1
kind: Service
metadata:
  name: sample-metrics
  namespace: samples
  labels:
    app: sample-metrics
spec:
  ports:
  - port: 8080
    targetPort: 8080
    name: metrics
  selector:
    app: sample-metrics
  type: ClusterIP
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: sample-metrics
  namespace: samples
spec:
  replicas: 1
  selector:
    matchLabels:
      app: sample-metrics
  template:
    metadata:
      labels:
        app: sample-metrics
    spec:
      containers:
      - name: metrics
        image: prom/node-exporter:latest
        ports:
        - containerPort: 9100
        args:
          - '--path.procfs=/host/proc'
          - '--path.rootfs=/rootfs'
          - '--path.sysfs=/host/sys'
          - '--collector.filesystem.mount-points-exclude=^/(sys|proc|dev|host|etc|rootfs/var/lib/docker/containers|rootfs/var/lib/docker/overlay2|rootfs/run/docker/netns|rootfs/var/lib/docker/aufs)($$|/)'
        volumeMounts:
          - name: proc
            mountPath: /host/proc
            readOnly: true
          - name: sys
            mountPath: /host/sys
            readOnly: true
          - name: rootfs
            mountPath: /rootfs
            readOnly: true
      volumes:
        - name: proc
          hostPath:
            path: /proc
        - name: sys
          hostPath:
            path: /sys
        - name: rootfs
          hostPath:
            path: /
      hostNetwork: true
      hostPID: true
EOF

    log_success "Monitoring example deployed"
}

# Get service URLs and access information
get_access_info() {
    log_info "Getting access information for deployed applications..."
    
    echo "================================"
    echo "Deployed Applications Access Info:"
    echo "================================"
    
    # Get cluster info
    local cluster_type=""
    if kubectl config current-context | grep -q "kind"; then
        cluster_type="kind"
        echo "Cluster Type: Kind"
        echo "Ingress HTTP: http://localhost"
        echo "Ingress HTTPS: https://localhost"
    elif kubectl config current-context | grep -q "minikube"; then
        cluster_type="minikube"
        echo "Cluster Type: Minikube"
        echo "Minikube IP: $(minikube ip 2>/dev/null || echo 'Unknown')"
        echo "Tunnel: Run 'minikube tunnel' in separate terminal for LoadBalancer access"
    elif systemctl is-active --quiet k3s 2>/dev/null; then
        cluster_type="k3s"
        echo "Cluster Type: K3s"
        echo "Ingress HTTP: http://localhost:30080"
        echo "Ingress HTTPS: https://localhost:30443"
        local node_ip=$(kubectl get nodes -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')
        echo "Node IP: $node_ip"
    fi
    
    echo ""
    echo "Applications:"
    echo "1. NGINX App:"
    echo "   - Access via: kubectl port-forward service/sample-nginx-service 8080:80 -n samples"
    echo "   - Then visit: http://localhost:8080"
    
    echo ""
    echo "2. Sample Web App with Ingress:"
    echo "   - Add to /etc/hosts: 127.0.0.1 sample-app.local"
    if [ "$cluster_type" = "k3s" ]; then
        echo "   - Visit: http://sample-app.local:30080"
    else
        echo "   - Visit: http://sample-app.local"
    fi
    
    echo ""
    echo "3. Persistent Storage App:"
    echo "   - Check logs: kubectl logs -f deployment/sample-storage-app -n samples"
    echo "   - View data: kubectl exec -it deployment/sample-storage-app -n samples -- cat /data/log.txt"
    
    echo ""
    echo "Useful Commands:"
    echo "  kubectl get all -n samples"
    echo "  kubectl logs -f deployment/sample-app -n samples"
    echo "  kubectl describe ingress -n samples"
    echo "================================"
}

# Main function
main() {
    log_info "Deploying sample applications..."
    
    # Deploy all samples
    deploy_nginx
    deploy_app_with_ingress
    deploy_pv_example
    deploy_monitoring
    
    # Show access information
    get_access_info
    
    log_success "Sample applications deployed successfully!"
    log_info "Use 'kubectl get all -n samples' to see all deployed resources"
    log_info "Use 'kubectl delete namespace samples' to remove all sample applications"
}

# Run main function if script is executed directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi