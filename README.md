# Kubernetes Testing Environment Setup

This project provides automated bash scripts to install and set up various Kubernetes environments for testing purposes.

## 🚀 Quick Start

```bash
# Interactive setup (recommended)
./setup.sh

# Or direct setup with Kind (fastest)
./scripts/setup-kind.sh

# Verify everything works
./scripts/verify-setup.sh
```

## Available Setup Options

1. **Kind (Kubernetes in Docker)** - Lightweight, fast setup using Docker containers
2. **Minikube** - Full-featured local Kubernetes cluster
3. **K3s** - Lightweight Kubernetes distribution for development and testing
4. **Azure Disk CSI Driver** - Enterprise-grade persistent storage using Azure Disks

## Prerequisites

- Docker installed and running
- Bash shell (Linux/macOS/WSL)
- Sudo privileges for some installations
- At least 4GB RAM and 2 CPU cores available

## Scripts Overview

- **`setup.sh`** - Interactive main menu for all options ⭐
- `setup-kind.sh` - Installs and configures Kind with a multi-node cluster
- `setup-minikube.sh` - Installs and starts Minikube with useful addons
- `setup-k3s.sh` - Installs and configures K3s cluster
- `setup-azure-csi.sh` - Installs Azure Disk CSI driver for persistent storage
- `verify-setup.sh` - Verifies Kubernetes installation and basic functionality
- `install-tools.sh` - Installs kubectl and other useful Kubernetes tools
- `cleanup.sh` - Removes installed components and clusters
- `deploy-samples.sh` - Deploys sample applications for testing
- `get-service-urls.sh` - Retrieves service access information

## Features

- ✅ Multi-node cluster support (Kind)
- ✅ Ingress controller setup
- ✅ Storage class configuration
- ✅ Sample application deployments
- ✅ Comprehensive verification tests
- ✅ Easy cleanup and reset
- ✅ Interactive user-friendly interface
- ✅ Auto-detection of OS and architecture

## Usage Examples

After setup, you can test your cluster:

```bash
# Check cluster status
kubectl get nodes

# Deploy a test application
kubectl create deployment nginx --image=nginx
kubectl expose deployment nginx --port=80 --type=NodePort

# Access applications (varies by setup type)
./scripts/get-service-urls.sh
```

## Documentation

- **[QUICKSTART.md](QUICKSTART.md)** - 5-minute quick start guide
- **[EXAMPLES.md](EXAMPLES.md)** - Real usage examples and workflows  
- **[AZURE-DISK-CSI-GUIDE.md](AZURE-DISK-CSI-GUIDE.md)** - Complete Azure Disk CSI implementation guide
- **[PROJECT-STRUCTURE.md](PROJECT-STRUCTURE.md)** - Detailed project structure
- **Sample manifests** in `/samples/` directory

## Testing the Project

Run the built-in test suite:
```bash
./test-project.sh
```

## Troubleshooting

### Common Issues
- **Docker not running**: Start Docker service
- **Permission denied**: Ensure scripts are executable (`chmod +x scripts/*.sh`)
- **Port conflicts**: Check if ports 80, 443, 6443 are available
- **Resource limits**: Ensure sufficient RAM/CPU available

See individual script files for more troubleshooting tips and detailed error handling.