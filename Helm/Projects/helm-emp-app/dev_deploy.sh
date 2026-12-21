
#!/bin/bash

set -e

# Project configuration
CLUSTER_NAME="kind"
NAMESPACE="dev"
RELEASE_NAME="employee-app-dev"

BACKEND_IMAGE="employee-backend-dev:v1"
FRONTEND_IMAGE="employee-frontend-dev:v1"

CHART_PATH="./helm/employee-app-dev"

echo "===================================="
echo " Employee Management Deployment"
echo "===================================="

# Step 1: Check project files
echo "[1/8] Checking project files..."

for file in backend/Dockerfile frontend/Dockerfile frontend/default.conf "$CHART_PATH/Chart.yaml"; do
    if [ ! -f "$file" ]; then
        echo "ERROR: Missing file: $file"
        exit 1
    fi
done

# Step 2: Build backend image
echo "[2/8] Building backend image..."
docker build -t "$BACKEND_IMAGE" ./backend

# Step 3: Build frontend image
echo "[3/8] Building frontend image..."
docker build -t "$FRONTEND_IMAGE" ./frontend

# Step 4: Create Kind cluster if it doesn't exist
echo "[4/8] Checking Kind cluster..."

if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
    kind create cluster --name "$CLUSTER_NAME"
else
    echo "Kind cluster already exists."
fi

kubectl cluster-info

# Step 5: Load Docker images into Kind
echo "[5/8] Loading images into Kind..."

kind load docker-image "$BACKEND_IMAGE" --name "$CLUSTER_NAME"
kind load docker-image "$FRONTEND_IMAGE" --name "$CLUSTER_NAME"

# Step 6: Validate Helm chart
echo "[6/8] Validating Helm chart..."

helm lint "$CHART_PATH"

# Step 7: Install application
echo "[7/8] Installing application..."

helm upgrade --install "$RELEASE_NAME" "$CHART_PATH" \
    --namespace "$NAMESPACE" \
    --create-namespace \
    --wait \
    --timeout 5m

# Step 8: Verify deployment
echo "[8/8] Checking deployment status..."

kubectl get pods -n "$NAMESPACE"
kubectl get svc -n "$NAMESPACE"
kubectl get pvc -n "$NAMESPACE"

echo "===================================="
echo " Deployment completed successfully!"
echo "===================================="

echo "To access the application, run:"
echo "kubectl port-forward --address 0.0.0.0 svc/employee-app-frontend 8080:80 -n $NAMESPACE"

# for kind only 
kubectl port-forward --address 0.0.0.0 svc/employee-app-frontend 8080:80 -n $NAMESPACE

