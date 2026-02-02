#!/bin/bash
# Test script to validate the project setup
# This script tests the project structure and script functionality

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test counters
TESTS_RUN=0
TESTS_PASSED=0

# Logging functions
test_start() {
    ((TESTS_RUN++))
    echo -e "${BLUE}[TEST $TESTS_RUN]${NC} $1"
}

test_pass() {
    ((TESTS_PASSED++))
    echo -e "${GREEN}[PASS]${NC} $1"
}

test_fail() {
    echo -e "${RED}[FAIL]${NC} $1"
}

test_warning() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

# Test project structure
test_project_structure() {
    test_start "Checking project structure"
    
    local errors=0
    
    # Check main files
    for file in "setup.sh" "README.md" "QUICKSTART.md" "PROJECT-STRUCTURE.md"; do
        if [ ! -f "$file" ]; then
            test_fail "Missing file: $file"
            ((errors++))
        fi
    done
    
    # Check directories
    for dir in "scripts" "config" "samples"; do
        if [ ! -d "$dir" ]; then
            test_fail "Missing directory: $dir"
            ((errors++))
        fi
    done
    
    # Check scripts
    local scripts=(
        "scripts/install-tools.sh"
        "scripts/setup-kind.sh"
        "scripts/setup-minikube.sh"
        "scripts/setup-k3s.sh"
        "scripts/verify-setup.sh"
        "scripts/deploy-samples.sh"
        "scripts/get-service-urls.sh"
        "scripts/cleanup.sh"
    )
    
    for script in "${scripts[@]}"; do
        if [ ! -f "$script" ]; then
            test_fail "Missing script: $script"
            ((errors++))
        elif [ ! -x "$script" ]; then
            test_fail "Script not executable: $script"
            ((errors++))
        fi
    done
    
    # Check config files
    for config in "config/kind-config.yaml"; do
        if [ ! -f "$config" ]; then
            test_fail "Missing config: $config"
            ((errors++))
        fi
    done
    
    # Check sample files
    local samples=(
        "samples/nginx-deployment.yaml"
        "samples/postgres-with-storage.yaml"
        "samples/multi-container-example.yaml"
    )
    
    for sample in "${samples[@]}"; do
        if [ ! -f "$sample" ]; then
            test_fail "Missing sample: $sample"
            ((errors++))
        fi
    done
    
    if [ $errors -eq 0 ]; then
        test_pass "Project structure is complete"
    else
        test_fail "Project structure has $errors issues"
    fi
}

# Test script syntax
test_script_syntax() {
    test_start "Checking script syntax"
    
    local errors=0
    
    # Check main setup script
    if ! bash -n setup.sh; then
        test_fail "Syntax error in setup.sh"
        ((errors++))
    fi
    
    # Check all scripts
    for script in scripts/*.sh; do
        if [ -f "$script" ]; then
            if ! bash -n "$script"; then
                test_fail "Syntax error in $script"
                ((errors++))
            fi
        fi
    done
    
    if [ $errors -eq 0 ]; then
        test_pass "All scripts have valid syntax"
    else
        test_fail "$errors scripts have syntax errors"
    fi
}

# Test YAML syntax
test_yaml_syntax() {
    test_start "Checking YAML syntax"
    
    local errors=0
    
    # Check if we have a YAML validator
    if ! command -v yamllint >/dev/null 2>&1 && ! python3 -c "import yaml" >/dev/null 2>&1; then
        test_warning "No YAML validator found, skipping YAML syntax check"
        return
    fi
    
    # Check config files
    for yaml_file in config/*.yaml samples/*.yaml; do
        if [ -f "$yaml_file" ]; then
            if command -v yamllint >/dev/null 2>&1; then
                if ! yamllint -d relaxed "$yaml_file" >/dev/null 2>&1; then
                    test_fail "YAML syntax error in $yaml_file"
                    ((errors++))
                fi
            elif python3 -c "import yaml; yaml.safe_load(open('$yaml_file'))" >/dev/null 2>&1; then
                # Python YAML check passed
                continue
            else
                test_fail "YAML syntax error in $yaml_file"
                ((errors++))
            fi
        fi
    done
    
    if [ $errors -eq 0 ]; then
        test_pass "All YAML files have valid syntax"
    else
        test_fail "$errors YAML files have syntax errors"
    fi
}

# Test prerequisites
test_prerequisites() {
    test_start "Checking prerequisites"
    
    local missing=()
    
    if ! command -v bash >/dev/null 2>&1; then
        missing+=("bash")
    fi
    
    if ! command -v curl >/dev/null 2>&1; then
        missing+=("curl")
    fi
    
    # Check Docker (not required but recommended)
    if ! command -v docker >/dev/null 2>&1; then
        test_warning "Docker not found - required for Kind and Minikube"
    elif ! docker info >/dev/null 2>&1; then
        test_warning "Docker not running - some features may not work"
    else
        test_pass "Docker is available and running"
    fi
    
    if [ ${#missing[@]} -eq 0 ]; then
        test_pass "All required prerequisites are available"
    else
        test_fail "Missing prerequisites: ${missing[*]}"
    fi
}

# Test script sourcing
test_script_sourcing() {
    test_start "Testing script sourcing and functions"
    
    # Test if install-tools.sh can be sourced
    if ! source scripts/install-tools.sh >/dev/null 2>&1; then
        test_fail "Cannot source install-tools.sh"
        return
    fi
    
    # Test if functions are available
    if ! declare -f log_info >/dev/null 2>&1; then
        test_fail "log_info function not found"
        return
    fi
    
    if ! declare -f command_exists >/dev/null 2>&1; then
        test_fail "command_exists function not found"
        return
    fi
    
    test_pass "Script sourcing and functions work correctly"
}

# Test file permissions
test_permissions() {
    test_start "Checking file permissions"
    
    local errors=0
    
    # Main setup script should be executable
    if [ ! -x "setup.sh" ]; then
        test_fail "setup.sh is not executable"
        ((errors++))
    fi
    
    # All scripts should be executable
    for script in scripts/*.sh; do
        if [ -f "$script" ] && [ ! -x "$script" ]; then
            test_fail "Script not executable: $script"
            ((errors++))
        fi
    done
    
    if [ $errors -eq 0 ]; then
        test_pass "All files have correct permissions"
    else
        test_fail "$errors files have permission issues"
    fi
}

# Display test results
show_results() {
    echo ""
    echo "=================================="
    echo "Test Results:"
    echo "=================================="
    echo "Tests run: $TESTS_RUN"
    echo "Tests passed: $TESTS_PASSED"
    echo "Tests failed: $((TESTS_RUN - TESTS_PASSED))"
    echo ""
    
    if [ $TESTS_PASSED -eq $TESTS_RUN ]; then
        echo -e "${GREEN}✅ All tests passed! The project setup is ready to use.${NC}"
        echo ""
        echo "Next steps:"
        echo "1. Run ./setup.sh to start the interactive setup"
        echo "2. Or run a specific setup script directly:"
        echo "   - ./scripts/setup-kind.sh (recommended)"
        echo "   - ./scripts/setup-minikube.sh"
        echo "   - ./scripts/setup-k3s.sh"
        return 0
    else
        echo -e "${RED}❌ Some tests failed. Please fix the issues before using the project.${NC}"
        return 1
    fi
}

# Main function
main() {
    echo -e "${BLUE}Kubernetes Setup Project Test Suite${NC}"
    echo "===================================="
    echo ""
    
    test_project_structure
    test_script_syntax
    test_yaml_syntax
    test_prerequisites
    test_script_sourcing
    test_permissions
    
    show_results
}

# Change to script directory
cd "$SCRIPT_DIR"

# Run tests
main "$@"