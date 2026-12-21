
#!/bin/bash

set -e

# Project configuration
CLUSTER_NAME="kind"
CHART_PATH="./helm/employee-app"
SERVICE_NAME="employee-app-frontend"

echo "===================================="
echo " Employee Management Deployment"
echo "===================================="

# Step 1: Select environment
echo ""
echo "Select deployment environment:"
echo "1. DEV"
echo "2. QA"
echo "3. STAGING"
echo "4. PROD"
echo ""

read -rp "Enter your choice (1-4): " ENV_CHOICE

case "$ENV_CHOICE" in
    1)
        ENV="dev"
        ;;
    2)
        ENV="qa"
        ;;
    3)
        ENV="staging"
        ;;
    4)
        ENV="prod"
        ;;    
    *)
        echo "ERROR: Invalid choice!"
        exit 1
        ;;
esac

# Step 2: Environment configuration
NAMESPACE="$ENV"
RELEASE_NAME="employee-app-$ENV"

BACKEND_IMAGE="employee-backend-$ENV:v1"
FRONTEND_IMAGE="employee-frontend-$ENV:v1"

VALUES_FILE="$CHART_PATH/values-$ENV.yaml"

echo ""
echo "Selected Environment: $ENV"
echo "Namespace: $NAMESPACE"
echo "Release Name: $RELEASE_NAME"
echo "Values File: $VALUES_FILE"
echo ""

# Step 3: Check project files
echo "[1/8] Checking project files..."

for file in backend/Dockerfile frontend/Dockerfile frontend/default.conf "$CHART_PATH/Chart.yaml" "$VALUES_FILE"; do
    if [ ! -f "$file" ]; then
        echo "ERROR: Missing file: $file"
        exit 1
    fi
done

# Step 4: Build backend image
echo "[2/8] Building backend image..."

docker build -t "$BACKEND_IMAGE" ./backend

# Step 5: Build frontend image
echo "[3/8] Building frontend image..."

docker build -t "$FRONTEND_IMAGE" ./frontend

# Step 6: Check Kind cluster
echo "[4/8] Checking Kind cluster..."

if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
    kind create cluster --name "$CLUSTER_NAME"
else
    echo "Kind cluster already exists."
fi

kubectl cluster-info

# Step 7: Load images and validate Helm chart
echo "[5/8] Loading Docker images into Kind..."

kind load docker-image "$BACKEND_IMAGE" --name "$CLUSTER_NAME"
kind load docker-image "$FRONTEND_IMAGE" --name "$CLUSTER_NAME"

echo "[6/8] Validating Helm chart..."

helm lint "$CHART_PATH" -f "$VALUES_FILE"

# Step 8: Deploy application
echo "[7/8] Installing application..."

helm upgrade --install "$RELEASE_NAME" "$CHART_PATH" \
    --namespace "$NAMESPACE" \
    --create-namespace \
    -f "$VALUES_FILE" \
    --wait \
    --timeout 1m

# Step 9: Verify deployment
echo "[8/8] Checking deployment status..."

kubectl get pods -n "$NAMESPACE"
kubectl get svc -n "$NAMESPACE"
kubectl get pvc -n "$NAMESPACE"

echo ""
echo "===================================="
echo " Deployment completed successfully!"
echo " Environment: $ENV"
echo " Namespace: $NAMESPACE"
echo "===================================="

if [ "$ENV" = "dev" ]; then
    APP_PORT=8080
elif [ "$ENV" = "qa" ]; then
    APP_PORT=8081
elif [ "$ENV" = "staging" ]; then
    APP_PORT=8082
else   
    APP_PORT=8083
fi

echo ""
echo "Application URL: Port $APP_PORT"
echo "Starting port forwarding..."

kubectl port-forward --address 0.0.0.0 \
    svc/"$SERVICE_NAME" "$APP_PORT:80" \
    -n "$NAMESPACE"
