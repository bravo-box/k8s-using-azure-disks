# Azure Disk CSI Driver Implementation Guide

## Overview

This guide provides complete steps to implement Azure Disk CSI driver for persistent storage in your Kubernetes cluster.

## Prerequisites

### Azure Requirements
1. **Azure Subscription** with appropriate permissions
2. **Resource Group** for storing disks
3. **Authentication method** (one of):
   - Managed Identity (if running on Azure VMs)
   - Service Principal
   - Azure CLI authentication

### Kubernetes Requirements
- Kubernetes cluster version 1.20+
- Admin access to the cluster
- CSI feature gates enabled (enabled by default in modern clusters)

## Quick Setup

### Option 1: Automated Installation
```bash
# Make script executable
chmod +x scripts/setup-azure-csi.sh

# Run the installation
./scripts/setup-azure-csi.sh
```

### Option 2: Manual Installation
Follow the step-by-step process below.

## Step-by-Step Implementation

### Step 1: Prepare Azure Credentials

#### Using Service Principal (Recommended for non-Azure clusters)
```bash
# Create service principal
az ad sp create-for-rbac --name "k8s-csi-driver" --role Contributor

# Set environment variables
export AZURE_CLIENT_ID="<app-id>"
export AZURE_CLIENT_SECRET="<password>"
export AZURE_TENANT_ID="<tenant-id>"
export AZURE_SUBSCRIPTION_ID="<subscription-id>"
export AZURE_RESOURCE_GROUP="<your-resource-group>"
export AZURE_LOCATION="eastus"
```

#### Using Managed Identity (For Azure VMs)
```bash
# Enable managed identity on your Azure VMs
az vm identity assign --name <vm-name> --resource-group <resource-group>

# Grant permissions
az role assignment create \
    --assignee <managed-identity-principal-id> \
    --role Contributor \
    --scope /subscriptions/<subscription-id>/resourceGroups/<resource-group>
```

### Step 2: Create Azure Credentials Secret

```bash
# Create cloud config file
cat > azure.json << EOF
{
    "cloud": "AzurePublicCloud",
    "tenantId": "${AZURE_TENANT_ID}",
    "subscriptionId": "${AZURE_SUBSCRIPTION_ID}",
    "resourceGroup": "${AZURE_RESOURCE_GROUP}",
    "location": "${AZURE_LOCATION}",
    "vmType": "standard",
    "aadClientId": "${AZURE_CLIENT_ID}",
    "aadClientSecret": "${AZURE_CLIENT_SECRET}",
    "useManagedIdentityExtension": true,
    "useInstanceMetadata": true
}
EOF

# Create Kubernetes secret
kubectl create secret generic azure-cloud-provider \
    --from-file=cloud-config=azure.json \
    --namespace=kube-system

# Clean up local file
rm azure.json
```

### Step 3: Install CSI Driver

#### Using Official Manifests
```bash
# Install CSI driver components
kubectl apply -f https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/v1.29.2/deploy/csi-azuredisk-controller.yaml
kubectl apply -f https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/v1.29.2/deploy/csi-azuredisk-node.yaml
kubectl apply -f https://raw.githubusercontent.com/kubernetes-sigs/azuredisk-csi-driver/v1.29.2/deploy/csi-azuredisk-driver.yaml
```

#### Using Custom Configuration
```bash
# Apply custom CSI driver configuration
kubectl apply -f config/azure-csi-driver.yaml
```

### Step 4: Create Storage Classes

```bash
# Apply Azure Disk storage classes
kubectl apply -f config/azure-storage-classes.yaml

# Set default storage class
kubectl patch storageclass azure-disk-standard \
    -p '{"metadata": {"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
```

### Step 5: Verify Installation

```bash
# Check CSI driver pods
kubectl get pods -n kube-system | grep csi-azuredisk

# Check storage classes
kubectl get storageclass

# Check CSI drivers
kubectl get csidrivers
```

Expected output:
```
NAME                                 READY   STATUS    RESTARTS   AGE
csi-azuredisk-controller-xxx         6/6     Running   0          5m
csi-azuredisk-node-xxx               3/3     Running   0          5m

NAME                        PROVISIONER          RECLAIMPOLICY   VOLUMEBINDINGMODE      ALLOWVOLUMEEXPANSION   AGE
azure-disk-standard         disk.csi.azure.com   Delete          WaitForFirstConsumer   true                   5m
azure-disk-premium          disk.csi.azure.com   Delete          WaitForFirstConsumer   true                   5m
```

### Step 6: Test Azure Disk Storage

```bash
# Create test namespace
kubectl create namespace azure-disk-test

# Apply test resources
kubectl apply -f samples/azure-disk-test.yaml

# Wait for PVC to be bound
kubectl wait --for=condition=bound pvc/azure-disk-test-pvc -n azure-disk-test --timeout=300s

# Check the test
kubectl get pods,pvc -n azure-disk-test

# Test data persistence
kubectl exec -n azure-disk-test azure-disk-test-pod -- \
    sh -c "echo 'Hello Azure Disk' > /mnt/azure/test.txt"

kubectl exec -n azure-disk-test azure-disk-test-pod -- \
    cat /mnt/azure/test.txt
```

## Storage Class Options

### Available Storage Classes

| Storage Class | Disk Type | Performance | Use Case |
|---|---|---|---|
| `azure-disk-standard` | Standard HDD | Basic | Development, logs, backups |
| `azure-disk-premium` | Premium SSD | High IOPS | Databases, high-performance apps |
| `azure-disk-ultra` | Ultra Disk | Highest IOPS | Critical databases, analytics |
| `azure-disk-premium-zrs` | Premium SSD ZRS | High availability | Mission-critical workloads |
| `azure-disk-premium-shared` | Shared Premium SSD | Multi-attach | Clustered applications |

### Custom Storage Class Example

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: my-custom-storage
provisioner: disk.csi.azure.com
parameters:
  skuName: Premium_LRS           # Storage type
  cachingmode: ReadWrite         # Caching mode
  fsType: ext4                   # File system
  kind: managed                  # Managed disk
  diskIOPSReadWrite: "500"       # Custom IOPS (Ultra only)
  diskMBpsReadWrite: "4"         # Custom throughput (Ultra only)
reclaimPolicy: Delete
allowVolumeExpansion: true
volumeBindingMode: WaitForFirstConsumer
```

## Usage Examples

### Basic PVC
```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: my-pvc
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: azure-disk-premium
  resources:
    requests:
      storage: 100Gi
```

### StatefulSet with Azure Disk
```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: database
spec:
  serviceName: database
  replicas: 3
  selector:
    matchLabels:
      app: database
  template:
    metadata:
      labels:
        app: database
    spec:
      containers:
      - name: postgres
        image: postgres:15
        volumeMounts:
        - name: data
          mountPath: /var/lib/postgresql/data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes:
        - ReadWriteOnce
      storageClassName: azure-disk-premium
      resources:
        requests:
          storage: 50Gi
```

## Advanced Configuration

### Volume Snapshots
```bash
# Install snapshot CRDs and controller
kubectl apply -f https://raw.githubusercontent.com/kubernetes-csi/external-snapshotter/master/client/config/crd/snapshot.storage.k8s.io_volumesnapshots.yaml
kubectl apply -f https://raw.githubusercontent.com/kubernetes-csi/external-snapshotter/master/client/config/crd/snapshot.storage.k8s.io_volumesnapshotcontents.yaml
kubectl apply -f https://raw.githubusercontent.com/kubernetes-csi/external-snapshotter/master/client/config/crd/snapshot.storage.k8s.io_volumesnapshotclasses.yaml
```

### Volume Snapshot Class
```yaml
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshotClass
metadata:
  name: azure-disk-snapshot-class
driver: disk.csi.azure.com
deletionPolicy: Delete
```

### Create Snapshot
```yaml
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshot
metadata:
  name: my-snapshot
spec:
  volumeSnapshotClassName: azure-disk-snapshot-class
  source:
    persistentVolumeClaimName: my-pvc
```

## Troubleshooting

### Common Issues

**1. CSI Driver Pods Not Starting**
```bash
# Check pod logs
kubectl logs -n kube-system deployment/csi-azuredisk-controller
kubectl logs -n kube-system daemonset/csi-azuredisk-node

# Check Azure credentials
kubectl get secret azure-cloud-provider -n kube-system -o yaml
```

**2. PVC Stuck in Pending**
```bash
# Check events
kubectl describe pvc <pvc-name>

# Check storage class
kubectl describe storageclass <storage-class-name>

# Check node capacity
kubectl describe nodes
```

**3. Permission Issues**
```bash
# Check Azure permissions
az role assignment list --assignee <client-id>

# Test Azure API access
az disk list --resource-group <resource-group>
```

### Useful Commands

```bash
# Check CSI driver status
kubectl get csidrivers

# List Azure disks
az disk list --resource-group <resource-group> --output table

# Check volume attachments
kubectl get volumeattachments

# Monitor events
kubectl get events --sort-by='.lastTimestamp'

# Check node CSI driver
kubectl get csinodes
```

## Cleanup

### Remove Test Resources
```bash
kubectl delete namespace azure-disk-test
```

### Uninstall CSI Driver
```bash
# Remove CSI driver
kubectl delete -f config/azure-csi-driver.yaml

# Remove storage classes
kubectl delete -f config/azure-storage-classes.yaml

# Remove secret
kubectl delete secret azure-cloud-provider -n kube-system
```

## Security Best Practices

1. **Use Managed Identity** when running on Azure VMs
2. **Limit permissions** to minimum required (Contributor on Resource Group)
3. **Encrypt disks** using Azure Disk Encryption
4. **Use RBAC** to control PVC creation
5. **Monitor disk access** using Azure Monitor

## Performance Tuning

1. **Choose appropriate disk type** based on IOPS requirements
2. **Enable read caching** for read-heavy workloads
3. **Use Premium SSD** for production databases
4. **Consider Ultra Disks** for extreme performance needs
5. **Monitor performance metrics** using Azure Monitor

This implementation provides enterprise-grade Azure Disk storage for your Kubernetes workloads with high performance, reliability, and Azure integration.