# Quick Start Guide

## 🚀 Get Started in 5 Minutes

### Option 1: Interactive Setup (Recommended)
```bash
./setup.sh
```
Follow the interactive menu to choose your preferred Kubernetes setup.

### Option 2: Direct Setup
Choose one of the following based on your needs:

**For Development/Testing (Recommended):**
```bash
./scripts/setup-kind.sh
```

**For Learning/Full Features:**
```bash
./scripts/setup-minikube.sh
```

**For Lightweight/Production-like:**
```bash
./scripts/setup-k3s.sh
```

## ✅ Verify Your Setup
```bash
./scripts/verify-setup.sh
```

## 🚀 Deploy Sample Applications
```bash
./scripts/deploy-samples.sh
```

## 🔍 Get Service Access Information
```bash
./scripts/get-service-urls.sh
```

## 🧹 Cleanup When Done
```bash
./scripts/cleanup.sh
```

---

## 📋 What Each Setup Provides

### Kind Setup
- ✅ Multi-node cluster (1 control plane + 2 workers)
- ✅ NGINX Ingress Controller
- ✅ MetalLB LoadBalancer
- ✅ Local registry support
- 🌐 Access: http://localhost, https://localhost

### Minikube Setup
- ✅ Single-node cluster with full features
- ✅ Dashboard, metrics-server, ingress addons
- ✅ Registry addon
- ✅ Easy tunnel for LoadBalancer services
- 🌐 Access: Use `minikube ip` and `minikube service`

### K3s Setup
- ✅ Production-ready lightweight cluster
- ✅ NGINX Ingress Controller on NodePorts
- ✅ Local path storage provisioner
- ✅ Minimal resource usage
- 🌐 Access: http://localhost:30080, https://localhost:30443

---

## 🎯 Quick Commands Reference

```bash
# Check cluster status
kubectl get nodes

# View all resources
kubectl get all --all-namespaces

# Port forward a service
kubectl port-forward service/my-service 8080:80

# View logs
kubectl logs -f deployment/my-app

# Execute into a pod
kubectl exec -it pod/my-pod -- /bin/bash

# Scale deployment
kubectl scale deployment my-app --replicas=3

# Apply configuration
kubectl apply -f my-config.yaml

# Delete resources
kubectl delete -f my-config.yaml
```

## 🆘 Troubleshooting

### Docker Issues
```bash
# Check Docker status
docker info

# Start Docker (varies by OS)
sudo systemctl start docker  # Linux
open -a Docker             # macOS
```

### kubectl Issues
```bash
# Check current context
kubectl config current-context

# List all contexts
kubectl config get-contexts

# Switch context
kubectl config use-context <context-name>

# Check cluster connectivity
kubectl cluster-info
```

### Kind Issues
```bash
# List clusters
kind get clusters

# Delete cluster
kind delete cluster --name k8s-test

# Load Docker image into Kind
kind load docker-image my-image:tag
```

### Minikube Issues
```bash
# Check status
minikube status

# Start with more resources
minikube start --memory=4096 --cpus=2

# Enable addon
minikube addons enable <addon-name>

# SSH into node
minikube ssh
```

### K3s Issues
```bash
# Check service status
sudo systemctl status k3s

# View logs
sudo journalctl -u k3s -f

# Restart service
sudo systemctl restart k3s
```