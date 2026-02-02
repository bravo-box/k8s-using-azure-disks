# Project Structure

```
k8s-azure-disks/
├── setup.sh                    # Main interactive setup script
├── README.md                   # Project overview and documentation
├── QUICKSTART.md              # Quick start guide
├── scripts/                   # Setup and utility scripts
│   ├── install-tools.sh       # Install kubectl and common tools
│   ├── setup-kind.sh          # Kind cluster setup
│   ├── setup-minikube.sh      # Minikube cluster setup  
│   ├── setup-k3s.sh           # K3s cluster setup
│   ├── verify-setup.sh        # Verify cluster installation
│   ├── deploy-samples.sh      # Deploy sample applications
│   ├── get-service-urls.sh    # Get service access information
│   └── cleanup.sh             # Cleanup clusters and resources
├── config/                    # Configuration files
│   └── kind-config.yaml       # Kind cluster configuration
└── samples/                   # Sample Kubernetes manifests
    ├── nginx-deployment.yaml
    ├── postgres-with-storage.yaml
    └── multi-container-example.yaml
```

## Script Descriptions

### Core Setup Scripts

**`setup.sh`** - Interactive main menu
- Provides user-friendly interface for all options
- Checks prerequisites
- Guides users through setup choices

**`install-tools.sh`** - Tool installation
- Installs kubectl
- Provides common utility functions
- Auto-detects OS and architecture

**`setup-kind.sh`** - Kind setup
- Creates multi-node cluster
- Installs NGINX Ingress Controller
- Configures MetalLB for LoadBalancer services
- Sources: install-tools.sh

**`setup-minikube.sh`** - Minikube setup  
- Starts Minikube with useful addons
- Enables ingress, dashboard, metrics-server
- Configures registry addon
- Sources: install-tools.sh

**`setup-k3s.sh`** - K3s setup
- Lightweight production-ready cluster
- Installs NGINX Ingress on NodePorts
- Configures local storage provisioner
- Sources: install-tools.sh

### Utility Scripts

**`verify-setup.sh`** - Cluster verification
- Tests kubectl connectivity
- Checks node status and system pods
- Tests basic functionality with sample deployment
- Verifies storage and ingress controllers
- Sources: install-tools.sh

**`deploy-samples.sh`** - Sample applications
- Deploys NGINX with ingress
- Creates persistent storage example
- Multi-container application demo
- Provides access instructions
- Sources: install-tools.sh

**`get-service-urls.sh`** - Service access info
- Auto-detects cluster type (Kind/Minikube/K3s)
- Provides appropriate access URLs
- Lists port-forward commands
- Shows ingress configuration
- Sources: install-tools.sh

**`cleanup.sh`** - Environment cleanup
- Removes all cluster types
- Cleans kubectl configurations
- Optional binary removal
- Docker resource cleanup
- Sources: install-tools.sh

## Configuration Files

**`config/kind-config.yaml`** - Kind cluster configuration
- Multi-node setup (1 control plane + 2 workers)
- Ingress-ready control plane node
- Port mappings for HTTP/HTTPS access
- Uses Kubernetes v1.28.0

## Sample Applications

**`samples/nginx-deployment.yaml`**
- Basic NGINX deployment with 3 replicas
- ClusterIP service and Ingress
- Resource limits and health checks
- Demonstrates basic web application setup

**`samples/postgres-with-storage.yaml`**
- PostgreSQL with persistent storage
- Secrets for database credentials  
- PVC for data persistence
- Health checks and resource limits

**`samples/multi-container-example.yaml`**
- Multi-container pod with sidecar pattern
- Init container for setup tasks
- Shared volumes between containers
- ConfigMap for configuration

## Dependencies

### Required
- **Docker** - Container runtime for Kind and Minikube
- **Bash** - Shell for script execution
- **curl** - Download binaries and apply manifests
- **sudo** - Administrative privileges for installations

### Auto-installed
- **kubectl** - Kubernetes CLI tool
- **kind** - Kubernetes in Docker (if chosen)
- **minikube** - Local Kubernetes cluster (if chosen)
- **k3s** - Lightweight Kubernetes (if chosen)

## Architecture Support

Scripts auto-detect and support:
- **Operating Systems**: Linux, macOS
- **Architectures**: amd64, arm64

## Network Access

### Kind
- Ingress: localhost:80, localhost:443
- Services: Port forwarding required

### Minikube  
- Services: `minikube service` command or tunneling
- Dashboard: `minikube dashboard`
- Ingress: Requires `minikube tunnel`

### K3s
- Ingress: localhost:30080, localhost:30443  
- Services: NodePort on host IP
- Direct node access available