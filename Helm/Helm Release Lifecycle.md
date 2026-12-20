
# Helm Release Lifecycle – Complete Guide

## 1. What is Helm Release Lifecycle?

The Helm Release Lifecycle describes the complete journey of an application managed by Helm in Kubernetes.

It includes:

1. Create a Helm chart.
2. Install an application.
3. Verify the deployment.
4. Upgrade the application.
5. Maintain release history.
6. Rollback to a previous version.
7. Uninstall the application.

### Simple Example

Suppose we have an application called `myapp`.

Initially, we deploy version 1 of the application.

After some time:
- Developers release new application code.
- We build a new Docker image.
- We update the image tag in Helm values.
- We upgrade the Helm release.
- Something goes wrong.
- We rollback to the previous working version.

This complete process is called the Helm Release Lifecycle.

---

## 2. Important Helm Concepts

Before understanding the lifecycle, let's understand some important terms.

| Term | Meaning |
|---|---|
| Helm | Package manager for Kubernetes |
| Helm Chart | Collection of files used to deploy Kubernetes applications |
| Release | An installed instance of a Helm chart |
| Revision | A version of a particular Helm release |
| values.yaml | Default configuration values |
| Chart.yaml | Contains chart information such as name and version |
| Templates | Contains Kubernetes YAML templates |
| Namespace | Logical separation of Kubernetes resources |
| Rollback | Return to a previous release revision |

### Example

Suppose we have a Helm chart named `myapp`.

```bash
helm create myapp
```

Install the chart:

```bash
helm install myapp-dev ./myapp -n dev --create-namespace
```

Here:

| Component | Value |
|---|---|
| Release name | myapp-dev |
| Chart name | myapp |
| Namespace | dev |
| Chart location | ./myapp |

**Important:** Chart name and release name are different concepts.

---

## 3. Helm Release Lifecycle Architecture

The general lifecycle looks like this:

```text
             Helm Chart
                 |
                 |
          helm install
                 |
                 v
          Release Revision 1
                 |
                 |
          helm upgrade
                 |
                 v
          Release Revision 2
                 |
                 |
          helm upgrade
                 |
                 v
          Release Revision 3
                 |
                 |
           Application Issue
                 |
                 |
           helm rollback
                 |
                 v
          Release Revision 4
          (Rollback to Revision 1)
                 |
                 |
          helm uninstall
                 |
                 v
           Release Removed
```

**Important:** Rollback creates a new revision. It does not simply delete the latest revision.

---

# 4. Stage 1 – Create a Helm Chart

The first step is creating a Helm chart.

Command:

```bash
helm create myapp
```

This creates the following directory structure:

```text
myapp/
│
├── Chart.yaml
├── values.yaml
├── charts/
├── templates/
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── ingress.yaml
│   ├── hpa.yaml
│   ├── serviceaccount.yaml
│   └── _helpers.tpl
│
└── .helmignore
```

### Important Files

| File | Purpose |
|---|---|
| Chart.yaml | Chart metadata |
| values.yaml | Default application configuration |
| templates/deployment.yaml | Kubernetes Deployment template |
| templates/service.yaml | Kubernetes Service template |
| templates/ingress.yaml | Kubernetes Ingress template |
| templates/_helpers.tpl | Reusable template functions |
| charts/ | Chart dependencies |
| .helmignore | Files to exclude when packaging |

### Example Chart.yaml

```yaml
apiVersion: v2
name: myapp
description: My application Helm chart
type: application
version: 0.1.0
appVersion: "1.0.0"
```

### Example values.yaml

```yaml
replicaCount: 2

image:
  repository: nginx
  tag: "1.27"
  pullPolicy: IfNotPresent

service:
  type: ClusterIP
  port: 80

resources:
  requests:
    cpu: 100m
    memory: 128Mi
  limits:
    cpu: 500m
    memory: 512Mi
```

### What happens here?

1. Helm creates the chart directory.
2. It creates default configuration files.
3. It creates Kubernetes templates.
4. These templates will be used during installation.

---

# 5. Stage 2 – Install a Helm Release

Now we install our application into Kubernetes.

Command:

```bash
helm install myapp ./myapp -n dev --create-namespace
```

### Command Explanation

| Part | Meaning |
|---|---|
| helm | Helm CLI |
| install | Install a new release |
| myapp | Release name |
| ./myapp | Local chart directory |
| -n dev | Target namespace |
| --create-namespace | Create namespace if it does not exist |

### What happens internally?

1. Helm reads Chart.yaml.
2. Helm reads values.yaml.
3. Helm processes the templates.
4. Helm generates Kubernetes YAML.
5. Helm submits the resources to the Kubernetes API server.
6. Kubernetes creates the requested resources.
7. Helm stores release information.
8. Helm creates the first release revision.

### Example Generated Deployment

Suppose the template generates:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: myapp
spec:
  replicas: 2
  selector:
    matchLabels:
      app: myapp
  template:
    metadata:
      labels:
        app: myapp
    spec:
      containers:
        - name: nginx
          image: nginx:1.27
          ports:
            - containerPort: 80
```

Kubernetes creates the Deployment and manages its Pods.

### Verify Installation

```bash
helm list -n dev

helm status myapp -n dev

kubectl get deployments -n dev

kubectl get pods -n dev

kubectl get services -n dev
```

### Expected Result

```text
NAME    NAMESPACE   REVISION   STATUS
myapp   dev         1          deployed
```

The release is now installed.

---

# 6. Stage 3 – Understand Helm Release Revision

A revision represents a recorded version of a Helm release.

Helm maintains revision history whenever a release is installed, upgraded or rolled back.

### Example

Initially:

```bash
helm install myapp ./myapp -n dev
```

Revision 1 is created.

Now upgrade the application:

```bash
helm upgrade myapp ./myapp \
  --set replicaCount=3 \
  -n dev
```

Revision 2 is created.

Upgrade again:

```bash
helm upgrade myapp ./myapp \
  --set replicaCount=5 \
  -n dev
```

Revision 3 is created.

### Revision History

| Operation | Revision | Replica Count |
|---|---:|---:|
| Initial installation | 1 | 2 |
| First upgrade | 2 | 3 |
| Second upgrade | 3 | 5 |

### Check History

```bash
helm history myapp -n dev
```

### Important Points

- Initial installation creates revision 1.
- Successful upgrades create new revisions.
- Rollback creates another revision.
- Previous revisions are maintained according to Helm history settings.
- Revision numbers increase over time.

---

# 7. Stage 4 – Upgrade a Helm Release

Suppose your application is running with two replicas.

Now developers want to increase the replica count to five.

Instead of manually editing the Kubernetes Deployment, we can update the Helm configuration.

### Current values.yaml

```yaml
replicaCount: 2
```

### Updated values.yaml

```yaml
replicaCount: 5
```

### Upgrade Command

```bash
helm upgrade myapp ./myapp \
  -f values.yaml \
  -n dev
```

### What happens internally?

1. Helm reads the existing release.
2. Helm reads the updated chart and values.
3. Helm renders the new Kubernetes manifests.
4. Helm compares the desired resources with the existing release.
5. Helm submits the required changes to Kubernetes.
6. Kubernetes updates the Deployment.
7. Kubernetes gradually creates or removes Pods according to the Deployment strategy.
8. Helm records a new release revision.

### Verify Upgrade

```bash
helm status myapp -n dev

helm history myapp -n dev

kubectl get deployment myapp -n dev

kubectl get pods -n dev
```

### Expected Result

| Revision | Replica Count | Status |
|---|---:|---|
| 1 | 2 | superseded |
| 2 | 5 | deployed |

### Production Example

In a production environment:

- Application traffic increases.
- The existing two replicas cannot handle the traffic.
- The DevOps Engineer increases replicas to five.
- Helm upgrades the Kubernetes Deployment.
- Kubernetes creates additional Pods.

This is a common Helm upgrade use case.

**Note:** A Helm upgrade does not guarantee that the application is healthy. Use readiness probes, monitoring and deployment verification.

---

# 8. Stage 5 – Helm Rollback

Rollback means returning a release to a previously recorded revision.

### Real Production Scenario

Suppose your application has three revisions.

| Revision | Application Version | Replica Count |
|---|---|---:|
| 1 | v1.0 | 2 |
| 2 | v1.1 | 3 |
| 3 | v1.2 | 5 |

After deploying v1.2, users report application errors.

As a DevOps Engineer, you investigate and decide to return to revision 2.

### Step 1: Check Release History

```bash
helm history myapp -n dev
```

### Step 2: Rollback to Revision 2

```bash
helm rollback myapp 2 -n dev
```

### Step 3: Verify Rollback

```bash
helm status myapp -n dev

helm history myapp -n dev

kubectl get deployments -n dev

kubectl get pods -n dev
```

### What happens internally?

1. Helm reads revision 2.
2. Helm uses the configuration and chart information from that revision.
3. Helm submits the corresponding Kubernetes resources.
4. Kubernetes updates the resources.
5. Helm creates a new revision representing the rollback.

### Updated Revision History

| Revision | Operation | Replica Count | Status |
|---|---|---:|---|
| 1 | Install | 2 | superseded |
| 2 | Upgrade | 3 | superseded |
| 3 | Upgrade | 5 | superseded |
| 4 | Rollback to revision 2 | 3 | deployed |

**Very Important Interview Point:**

When you rollback to revision 2, Helm does not make revision 2 active again as the latest revision.

Instead, it creates revision 4 using the state of revision 2.

### Rollback to Previous Revision

```bash
helm rollback myapp 0 -n dev
```

Here, revision 0 means the previous release revision.

---

# 9. Stage 6 – Helm Release Status

Helm maintains different statuses to describe the state of a release.

| Status | Meaning |
|---|---|
| deployed | Release successfully deployed |
| failed | Installation or upgrade failed |
| pending-install | Installation is in progress |
| pending-upgrade | Upgrade is in progress |
| pending-rollback | Rollback is in progress |
| uninstalling | Release is being uninstalled |
| uninstalled | Release has been uninstalled |
| superseded | An older revision has been replaced |

### Check Release Status

```bash
helm status myapp -n dev
```

### Production Troubleshooting Example

Suppose your Helm upgrade fails.

First, check:

```bash
helm status myapp -n dev
```

Then:

```bash
helm history myapp -n dev
```

Check Kubernetes resources:

```bash
kubectl get pods -n dev

kubectl get events -n dev --sort-by=.metadata.creationTimestamp

kubectl describe deployment myapp -n dev

kubectl logs <pod-name> -n dev
```

Identify the root cause before deciding whether to retry or rollback.

---

# 10. Stage 7 – Helm Uninstallation

Uninstallation means removing a Helm release.

Suppose we no longer need the application in the dev environment.

Command:

```bash
helm uninstall myapp -n dev
```

### What happens internally?

1. Helm identifies the release.
2. Helm requests deletion of resources managed by the release.
3. Kubernetes processes the deletion requests.
4. Helm removes the active release record.
5. The release is no longer installed.

### Verify Removal

```bash
helm list -n dev

kubectl get pods -n dev

kubectl get deployments -n dev

kubectl get services -n dev
```

### Important Note

Uninstalling a Helm release does not necessarily remove every related resource.

For example:
- Resources with Helm keep policies may remain.
- PersistentVolumes may remain depending on their reclaim policy.
- Resources created outside Helm are not automatically removed.
- Some external resources may require separate cleanup.

### Keep Release History

To uninstall a release but retain its release history:

```bash
helm uninstall myapp -n dev --keep-history
```

This allows the uninstalled release history to be inspected.

---

# 11. Helm Release Storage

An important production concept is understanding where Helm stores release information.

Helm 3 normally stores release information inside Kubernetes Secrets.

Check Helm release Secrets:

```bash
kubectl get secrets -n dev
```

You may see something like:

```text
sh.helm.release.v1.myapp.v1
sh.helm.release.v1.myapp.v2
sh.helm.release.v1.myapp.v3
```

### What does this mean?

| Secret Name | Meaning |
|---|---|
| sh.helm.release.v1.myapp.v1 | Release revision 1 |
| sh.helm.release.v1.myapp.v2 | Release revision 2 |
| sh.helm.release.v1.myapp.v3 | Release revision 3 |

### Important Points

- Helm 3 uses Secrets as its default release storage backend.
- Each stored revision contains release information.
- This information helps Helm perform upgrades and rollbacks.
- Release storage can also be configured to use ConfigMaps or SQL.
- Do not manually delete Helm release Secrets because this can break release management and history.

---

# 12. Helm Install vs Upgrade vs Rollback

| Feature | Install | Upgrade | Rollback |
|---|---|---|---|
| Purpose | Install a new release | Update existing release | Return to an earlier revision |
| Creates revision | Yes | Yes | Yes |
| Requires existing release | No | Yes | Yes |
| Changes resources | Creates them | Updates them as needed | Restores an earlier recorded state |
| Common use case | First deployment | New application version | Failed deployment recovery |

---

# 13. Production Deployment Scenario

Let's understand how Helm works in a real DevOps project.

### Project Architecture

```text
Developer
    |
    v
GitHub Repository
    |
    v
Jenkins Pipeline
    |
    v
Build Docker Image
    |
    v
Push Image to ECR
    |
    v
Update Helm Values
    |
    v
Helm Upgrade
    |
    v
Kubernetes Cluster
    |
    v
Deployment
    |
    v
Pods
    |
    v
Kubernetes Service
    |
    v
Users
```

### Real-Time Scenario

Suppose developers release a new version of an application.

Existing application:

```yaml
image:
  repository: myapp
  tag: "v1.0"
```

New application:

```yaml
image:
  repository: myapp
  tag: "v2.0"
```

### Step 1: Build New Docker Image

```bash
docker build -t myapp:v2.0 .
```

### Step 2: Push Image to ECR

```bash
docker push <ecr-repository-url>:v2.0
```

### Step 3: Update Helm Values

```yaml
image:
  repository: <ecr-repository-url>
  tag: "v2.0"
```

### Step 4: Upgrade Helm Release

```bash
helm upgrade myapp ./myapp \
  -f values-prod.yaml \
  -n production \
  --wait \
  --timeout 5m
```

### Step 5: Verify Deployment

```bash
helm status myapp -n production

kubectl get pods -n production

kubectl rollout status deployment/myapp -n production
```

### Step 6: Application Failure

Suppose the new version has a critical bug.

We check the release history:

```bash
helm history myapp -n production
```

Then rollback:

```bash
helm rollback myapp 1 -n production
```

### Step 7: Verify Recovery

```bash
kubectl get pods -n production

kubectl get deployment myapp -n production

helm status myapp -n production
```

The application should return to the previously recorded Helm release configuration.

**Production Note:** Helm rollback does not automatically undo database migrations, external API changes or other side effects. These require separate recovery planning.

---

# 14. Helm with Jenkins and Argo CD

## Helm with Jenkins

Jenkins can execute Helm commands as part of a CI/CD pipeline.

Example:

```groovy
pipeline {
    agent any

    stages {
        stage('Deploy') {
            steps {
                sh '''
                    helm upgrade --install myapp ./helm/myapp \
                      -f ./helm/myapp/values-prod.yaml \
                      -n production \
                      --create-namespace \
                      --wait \
                      --timeout 5m
                '''
            }
        }
    }
}
```

### Workflow

1. Developer pushes code to GitHub.
2. Jenkins starts the pipeline.
3. Jenkins builds the Docker image.
4. Jenkins pushes the image to ECR.
5. Jenkins updates the image tag.
6. Jenkins runs the Helm upgrade command.
7. Kubernetes deploys the new version.

## Helm with Argo CD

Argo CD supports Helm charts as an application source.

Example:

```yaml
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: myapp
  namespace: argocd
spec:
  project: default

  source:
    repoURL: https://github.com/example/devops-repo.git
    targetRevision: main
    path: helm/myapp

    helm:
      valueFiles:
        - values-prod.yaml

  destination:
    server: https://kubernetes.default.svc
    namespace: production

  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
```

### Workflow

1. Developer changes Helm values in Git.
2. Argo CD detects the Git change.
3. Argo CD renders the Helm chart.
4. Argo CD compares desired and live Kubernetes resources.
5. Argo CD synchronizes the resources.
6. Kubernetes applies the changes.

**Important:** Argo CD uses Helm to render charts, but Argo CD manages the application synchronization lifecycle. It does not normally create Helm releases using `helm install` in the same way as a traditional Helm deployment.

---

# 15. Important Production Troubleshooting Scenarios

## Scenario 1: Helm Installation Failed

**Problem:** Helm installation fails.

Commands:

```bash
helm install myapp ./myapp -n dev

helm status myapp -n dev

helm history myapp -n dev

kubectl get events -n dev
```

Possible causes:
- Incorrect YAML syntax.
- Invalid chart templates.
- Namespace does not exist.
- Insufficient Kubernetes permissions.
- Resource already exists and cannot be adopted.
- Invalid container image.

Solution:
1. Run `helm lint`.
2. Run `helm template`.
3. Check Kubernetes events.
4. Fix the root cause.
5. Retry installation.

## Scenario 2: Helm Upgrade Failed

**Problem:** Application upgrade fails.

Commands:

```bash
helm history myapp -n production

helm status myapp -n production

kubectl get pods -n production

kubectl get events -n production
```

Solution:
1. Identify the failed revision.
2. Check the application logs.
3. Check Kubernetes events.
4. Fix the issue or rollback to the last working revision.

## Scenario 3: Pod CrashLoopBackOff After Upgrade

Commands:

```bash
kubectl get pods -n production

kubectl describe pod <pod-name> -n production

kubectl logs <pod-name> -n production

kubectl logs <pod-name> -n production --previous
```

Possible causes:
- Application startup failure.
- Incorrect environment variables.
- Database connectivity issues.
- Incorrect application configuration.

Solution:

Fix the issue or rollback if the new release is causing the failure.

## Scenario 4: ImagePullBackOff After Upgrade

Commands:

```bash
kubectl describe pod <pod-name> -n production

kubectl get pods -n production
```

Possible causes:
- Incorrect image name.
- Incorrect image tag.
- ECR authentication issue.
- Missing image pull permissions.

Solution:

Verify the image and registry permissions, then upgrade with the correct image configuration.

## Scenario 5: Helm Release Is Stuck in Pending Status

Commands:

```bash
helm status myapp -n production

helm history myapp -n production

kubectl get events -n production
```

Possible causes:
- An operation is still running.
- A previous deployment operation failed.
- Kubernetes API issues.
- A Helm hook is taking too long.

Solution:

Investigate the active operation and its cause. Avoid starting multiple upgrades or deleting release Secrets manually.

---

# 16. Important Helm Interview Questions

### Q1. What is a Helm Release?

A Helm release is an installed instance of a Helm chart in a Kubernetes cluster.

### Q2. What is a Helm Release Lifecycle?

It is the complete process of installing, upgrading, managing, rolling back and uninstalling an application using Helm.

### Q3. What is a Helm Revision?

A revision is a recorded version of a particular Helm release.

### Q4. What happens when we upgrade a Helm release?

Helm renders the updated chart, applies the required resource changes to Kubernetes and records a new revision.

### Q5. Does rollback create a new revision?

Yes. Rollback creates a new revision using the configuration and chart state of the selected previous revision.

### Q6. Where does Helm store release information?

By default, Helm 3 stores release information in Kubernetes Secrets.

### Q7. How do you check Helm release history?

```bash
helm history myapp -n production
```

### Q8. How do you rollback a failed deployment?

```bash
helm rollback myapp 2 -n production
```

### Q9. What happens if we uninstall a Helm release?

Helm requests the deletion of resources managed by the release and removes the active release record. Some resources may remain depending on their policies and lifecycle.

### Q10. What is the difference between Helm Chart and Helm Release?

- Chart is the application deployment package.
- Release is an installed instance of that chart.

### Q11. Can we install the same chart multiple times?

Yes. We can install the same chart with different release names and namespaces.

### Q12. What happens if a Helm upgrade fails?

The release may enter a failed state. We investigate the issue and can retry or rollback. Using `--atomic` can automatically roll back a failed upgrade.

### Q13. How do you deploy a new application version using Helm?

Update the Docker image tag in the values file and run:

```bash
helm upgrade myapp ./myapp -f values-prod.yaml -n production
```

### Q14. What is the difference between Helm and kubectl?

- Helm manages applications using charts and releases.
- kubectl directly interacts with Kubernetes resources.

### Q15. How do Jenkins and Helm work together?

Jenkins runs Helm commands during the CI/CD pipeline to deploy or upgrade applications in Kubernetes.

---

# 17. Quick Revision Notes

| Concept | Important Point |
|---|---|
| Helm Chart | Application deployment package |
| Helm Release | Installed chart instance |
| Revision 1 | Initial installation |
| Upgrade | Creates a new revision |
| Rollback | Restores an earlier recorded release state |
| Rollback revision | Creates a new revision |
| Helm History | Shows release revisions |
| Helm Status | Shows release information and status |
| Helm Uninstall | Removes an installed release |
| Helm Storage | Kubernetes Secrets by default in Helm 3 |
| Jenkins Integration | Automates Helm deployments |
| Argo CD Integration | Uses Helm charts for GitOps deployments |

## Most Important Commands

```bash
# Create chart
helm create myapp

# Install release
helm install myapp ./myapp -n dev --create-namespace

# Check release
helm status myapp -n dev

# Upgrade release
helm upgrade myapp ./myapp -n dev

# Check release history
helm history myapp -n dev

# Rollback to revision 1
helm rollback myapp 1 -n dev

# List releases
helm list -A

# Uninstall release
helm uninstall myapp -n dev

# Check Helm release Secrets
kubectl get secrets -n dev
```

---

# 18. Practical Assignments

Try these assignments in your Kubernetes lab.

### Assignment 1: Basic Installation

1. Create a Helm chart called `nginx-app`.
2. Install it in the `dev` namespace.
3. Check the release status.
4. Verify the Pods and Services.

### Assignment 2: Upgrade

1. Initially deploy two replicas.
2. Upgrade the application to four replicas.
3. Check the release history.
4. Verify the number of Pods.

### Assignment 3: Rollback

1. Deploy the application with two replicas.
2. Upgrade to four replicas.
3. Upgrade again to six replicas.
4. Rollback to the first revision.
5. Check the current replica count.
6. Check the release history.

### Assignment 4: Production Troubleshooting

1. Deploy an application using Helm.
2. Update the image tag to an invalid image.
3. Perform a Helm upgrade.
4. Observe the Pod status.
5. Check the release history.
6. Identify the last working revision.
7. Perform rollback.
8. Verify application recovery.

### Assignment 5: CI/CD Integration

1. Create a GitHub repository.
2. Store your Helm chart in Git.
3. Create a Jenkins pipeline.
4. Build a Docker image.
5. Push the image to AWS ECR.
6. Update the Helm values file.
7. Deploy using Helm.
8. Verify the Kubernetes deployment.

---

# 19. Final Interview Explanation

**Question: Explain the Helm Release Lifecycle in a production environment.**

**Answer:**

In our production environment, we use Helm to manage Kubernetes application deployments.

First, we maintain Helm charts with separate values files for development, staging and production environments.

When developers release new application code, Jenkins builds a Docker image and pushes it to AWS ECR.

After that, we update the image tag in the Helm values file and execute the Helm upgrade command.

Helm renders the templates and applies the required changes to Kubernetes.

We verify the deployment using Helm status, Helm history and kubectl commands.

If the new deployment causes any production issue, we investigate the logs and Kubernetes events. If required, we rollback to the previous working revision using the Helm rollback command.

This helps us manage application deployments, upgrades and recovery in a consistent way.

---

**End of Helm Release Lifecycle Notes**
