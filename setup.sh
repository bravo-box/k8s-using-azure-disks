#!/bin/bash
set -euo pipefail

# Main setup script for Kubernetes testing environment
# This script provides an interactive menu to choose setup options

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Display banner
show_banner() {
    echo -e "${CYAN}"
    cat << 'EOF'
╦╔═┌─┐  ┌─┐┌─┐┌┬┐┬ ┬┌─┐
╠╩╗│ └─┐└─┐├┤  │ │ │├─┘
╩ ╩└─└─┘└─┘└─┘ ┴ └─┘┴  
Kubernetes Testing Environment Setup
EOF
    echo -e "${NC}"
    echo "Welcome to the Kubernetes setup utility!"
    echo "This tool will help you set up a local Kubernetes cluster for testing."
    echo ""
}

# Display menu
show_menu() {
    echo -e "${BLUE}Available Setup Options:${NC}"
    echo ""
    echo "  1) Kind (Kubernetes in Docker) - Recommended for testing"
    echo "     • Fast and lightweight"
    echo "     • Multi-node cluster support"
    echo "     • Great for CI/CD and development"
    echo ""
    echo "  2) Minikube - Full-featured local cluster"
    echo "     • Complete Kubernetes experience"
    echo "     • Built-in dashboard"
    echo "     • Many useful addons"
    echo ""
    echo "  3) K3s - Lightweight production-ready cluster"
    echo "     • Minimal resource usage"
    echo "     • Single binary installation"
    echo "     • Good for edge/IoT scenarios"
    echo ""
    echo "  4) Install tools only (kubectl)"
    echo ""
    echo "  5) Setup Azure Disk CSI Driver"
    echo ""
    echo "  6) Deploy sample applications"
    echo ""
    echo "  7) Verify existing setup"
    echo ""
    echo "  8) Get service URLs"
    echo ""
    echo "  9) Cleanup/Remove clusters"
    echo ""
    echo "  q) Quit"
    echo ""
}

# Check prerequisites
check_prerequisites() {
    echo -e "${YELLOW}Checking prerequisites...${NC}"
    
    local missing_deps=()
    
    # Check for Docker
    if ! command -v docker >/dev/null 2>&1; then
        missing_deps+=("docker")
    elif ! docker info >/dev/null 2>&1; then
        echo -e "${RED}Docker is installed but not running. Please start Docker.${NC}"
        return 1
    fi
    
    # Check for curl
    if ! command -v curl >/dev/null 2>&1; then
        missing_deps+=("curl")
    fi
    
    if [ ${#missing_deps[@]} -ne 0 ]; then
        echo -e "${RED}Missing dependencies: ${missing_deps[*]}${NC}"
        echo "Please install the missing dependencies and try again."
        return 1
    fi
    
    echo -e "${GREEN}✓ Prerequisites check passed${NC}"
    echo ""
}

# Main menu loop
main_menu() {
    while true; do
        show_menu
        echo -n "Choose an option: "
        read -r choice
        echo ""
        
        case $choice in
            1)
                echo -e "${GREEN}Setting up Kind cluster...${NC}"
                "${SCRIPT_DIR}/scripts/setup-kind.sh"
                ;;
            2)
                echo -e "${GREEN}Setting up Minikube cluster...${NC}"
                "${SCRIPT_DIR}/scripts/setup-minikube.sh"
                ;;
            3)
                echo -e "${GREEN}Setting up K3s cluster...${NC}"
                "${SCRIPT_DIR}/scripts/setup-k3s.sh"
                ;;
            4)
                echo -e "${GREEN}Installing Kubernetes tools...${NC}"
                "${SCRIPT_DIR}/scripts/install-tools.sh"
                ;;
            5)
                echo -e "${GREEN}Setting up Azure Disk CSI Driver...${NC}"
                "${SCRIPT_DIR}/scripts/setup-azure-csi.sh"
                ;;
            6)
                echo -e "${GREEN}Deploying sample applications...${NC}"
                "${SCRIPT_DIR}/scripts/deploy-samples.sh"
                ;;
            7)
                echo -e "${GREEN}Verifying Kubernetes setup...${NC}"
                "${SCRIPT_DIR}/scripts/verify-setup.sh"
                ;;
            8)
                echo -e "${GREEN}Getting service URLs...${NC}"
                "${SCRIPT_DIR}/scripts/get-service-urls.sh"
                ;;
            9)
                echo -e "${YELLOW}Starting cleanup process...${NC}"
                "${SCRIPT_DIR}/scripts/cleanup.sh"
                ;;
            q|Q)
                echo -e "${CYAN}Thank you for using K8s Setup! Goodbye!${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}Invalid option. Please try again.${NC}"
                echo ""
                ;;
        esac
        
        echo ""
        echo -e "${BLUE}Press Enter to continue...${NC}"
        read -r
        clear
        show_banner
    done
}

# Main function
main() {
    clear
    show_banner
    
    # Check prerequisites
    if ! check_prerequisites; then
        exit 1
    fi
    
    # Start main menu
    main_menu
}

# Run main function
main "$@"