# Example Usage

This document shows real examples of using the Kubernetes setup scripts.

## Interactive Setup Example

```bash
$ ./setup.sh

╦╔═┌─┐  ┌─┐┌─┐┌┬┐┬ ┬┌─┐
╠╩╗│ └─┐└─┐├┤  │ │ │├─┘
╩ ╩└─└─┘└─┘└─┘ ┴ └─┘┴  
Kubernetes Testing Environment Setup

Welcome to the Kubernetes setup utility!
This tool will help you set up a local Kubernetes cluster for testing.

Available Setup Options:

  1) Kind (Kubernetes in Docker) - Recommended for testing
  2) Minikube - Full-featured local cluster
  3) K3s - Lightweight production-ready cluster
  4) Install tools only (kubectl)
  5) Deploy sample applications
  6) Verify existing setup
  7) Get service URLs
  8) Cleanup/Remove clusters
  q) Quit

Choose an option: 1

Setting up Kind cluster...
[INFO] Starting Kind Kubernetes setup...
[SUCCESS] Docker is running
[INFO] kubectl is already installed
[INFO] Installing Kind...
[SUCCESS] Kind installed successfully
[INFO] Creating Kind cluster...
[SUCCESS] Kind cluster created successfully
[INFO] Installing NGINX Ingress Controller...
[SUCCESS] NGINX Ingress Controller installed successfully
[SUCCESS] Kind Kubernetes cluster setup completed!
```

## Direct Script Usage Examples

### Setup Kind Cluster
```bash
$ ./scripts/setup-kind.sh
[INFO] Starting Kind Kubernetes setup...
[SUCCESS] Docker is running
[INFO] kubectl is already installed
[INFO] Installing Kind v0.20.0...
[SUCCESS] Kind installed successfully
[INFO] Kind configuration created
[INFO] Creating Kind cluster...
[SUCCESS] Kind cluster created successfully
[INFO] Installing NGINX Ingress Controller...
[SUCCESS] NGINX Ingress Controller installed successfully
[SUCCESS] Kind Kubernetes cluster setup completed!
```

### Verify Installation
```bash
$ ./scripts/verify-setup.sh
[INFO] Starting Kubernetes cluster verification...
[INFO] Verifying kubectl connection...
[SUCCESS] kubectl connection verified
[INFO] Checking cluster nodes...
[INFO] Found 3 node(s):
NAME                STATUS   ROLES           AGE   VERSION
k8s-test-control-plane   Ready    control-plane   2m    v1.28.0
k8s-test-worker         Ready    <none>          1m    v1.28.0
k8s-test-worker2        Ready    <none>          1m    v1.28.0
[SUCCESS] All nodes are ready
[SUCCESS] Kubernetes cluster verification completed successfully!
```

### Deploy Sample Applications
```bash
$ ./scripts/deploy-samples.sh
[INFO] Deploying sample applications...
[INFO] Deploying sample NGINX application...
[SUCCESS] NGINX application deployed
[INFO] Deploying application with ingress...
[SUCCESS] Sample application with ingress deployed
[INFO] Deploying persistent volume example...
[SUCCESS] Persistent volume example deployed

================================
Deployed Applications Access Info:
================================
Cluster Type: Kind
Ingress HTTP: http://localhost
Ingress HTTPS: https://localhost

Applications:
1. NGINX App:
   - Access via: kubectl port-forward service/sample-nginx-service 8080:80 -n samples
   - Then visit: http://localhost:8080

2. Sample Web App with Ingress:
   - Add to /etc/hosts: 127.0.0.1 sample-app.local
   - Visit: http://sample-app.local
```

### Get Service Information
```bash
$ ./scripts/get-service-urls.sh
[INFO] Retrieving service URLs and access information...
================================
Cluster Type: kind
Current Context: kind-k8s-test
================================
Kind Cluster Access Information:

Service Port Forwards (run these commands in separate terminals):

Ingress Access:
  HTTP: http://localhost
  HTTPS: https://localhost

Available Ingress Rules:
NAMESPACE   NAME                  CLASS    HOSTS               ADDRESS     PORTS   AGE
samples     sample-app-ingress    <none>   sample-app.local    localhost   80      5m

Add these entries to /etc/hosts for ingress access:
  127.0.0.1 sample-app.local
```

### Test Applications
```bash
# Add to /etc/hosts
echo "127.0.0.1 sample-app.local" | sudo tee -a /etc/hosts

# Test ingress
curl http://sample-app.local
# Should return the sample application HTML

# Test port forwarding
kubectl port-forward service/sample-nginx-service 8080:80 -n samples &
curl http://localhost:8080
# Should return NGINX welcome page
```

### View Cluster Resources
```bash
$ kubectl get all --all-namespaces
NAMESPACE            NAME                                         READY   STATUS    RESTARTS   AGE
ingress-nginx        pod/ingress-nginx-controller-xyz             1/1     Running   0          10m
kube-system          pod/coredns-abc123                           1/1     Running   0          12m
kube-system          pod/etcd-k8s-test-control-plane              1/1     Running   0          12m
samples              pod/sample-app-xyz                           1/1     Running   0          5m
samples              pod/sample-nginx-xyz                         1/1     Running   0          5m

NAMESPACE        NAME                         TYPE           CLUSTER-IP      EXTERNAL-IP   PORT(S)                      AGE
default          service/kubernetes           ClusterIP      10.96.0.1       <none>        443/TCP                      12m
ingress-nginx    service/ingress-nginx-controller ClusterIP      10.96.123.45    <none>        80/TCP,443/TCP              10m
samples          service/sample-app-service   ClusterIP      10.96.67.89     <none>        80/TCP                       5m
samples          service/sample-nginx-service ClusterIP      10.96.234.56    <none>        80/TCP                       5m
```

### Cleanup
```bash
$ ./scripts/cleanup.sh
This will remove all Kubernetes clusters and configurations.
The following will be cleaned up:
  - Kind clusters
  - Minikube cluster
  - K3s installation
  - kubectl contexts
  - Test resources

Are you sure you want to continue? (y/N): y
[INFO] Starting cleanup of Kubernetes environment...
[INFO] Cleaning up Kind clusters...
[INFO] Deleting Kind cluster: k8s-test
[SUCCESS] Kind clusters cleaned up
[SUCCESS] Kubernetes environment cleanup completed!
```

## Common Workflows

### Development Workflow
```bash
# 1. Set up cluster
./scripts/setup-kind.sh

# 2. Deploy your application
kubectl apply -f my-app.yaml

# 3. Port forward to test
kubectl port-forward service/my-app 8080:80

# 4. Make changes and redeploy
kubectl apply -f my-app.yaml

# 5. Cleanup when done
./scripts/cleanup.sh
```

### Testing Workflow
```bash
# 1. Set up cluster
./scripts/setup-kind.sh

# 2. Deploy samples to test cluster
./scripts/deploy-samples.sh

# 3. Run tests
./scripts/verify-setup.sh

# 4. Deploy your test applications
kubectl apply -f test-manifests/

# 5. Cleanup
kubectl delete namespace samples
./scripts/cleanup.sh
```

### Learning Workflow
```bash
# 1. Set up full-featured cluster
./scripts/setup-minikube.sh

# 2. Explore the dashboard
minikube dashboard

# 3. Deploy samples
./scripts/deploy-samples.sh

# 4. Experiment with kubectl commands
kubectl get pods --all-namespaces
kubectl describe pod <pod-name>
kubectl logs <pod-name>

# 5. Try different resource types
kubectl apply -f samples/
kubectl get ingress,services,deployments
```