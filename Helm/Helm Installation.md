
# Helm – Complete Command Reference

## 1. Helm Installation Commands

| No. | Task | Command |
|---:|---|---|
| 1 | Check Helm version | `helm version` |
| 2 | Create a chart | `helm create myapp` |
| 3 | Add a chart repository | `helm repo add bitnami https://charts.bitnami.com/bitnami` |
| 4 | Update repository information | `helm repo update` |
| 5 | Search for a chart | `helm search repo nginx` |
| 6 | Install a chart | `helm install myapp ./myapp` |
| 7 | Install into a namespace | `helm install myapp ./myapp -n dev --create-namespace` |
| 8 | List all installed releases | `helm list -A` |
| 9 | Check release status | `helm status myapp -n dev` |
| 10 | Upgrade an application | `helm upgrade myapp ./myapp -f values-prod.yaml -n production` |
| 11 | Rollback to previous revision | `helm rollback myapp 0 -n production` |
| 12 | Check release history | `helm history myapp -n production` |
| 13 | Uninstall a release | `helm uninstall myapp -n production` |
| 14 | Update chart dependencies | `helm dependency update ./myapp` |
| 15 | Validate chart | `helm lint ./myapp` |
| 16 | Preview generated YAML | `helm template myapp ./myapp` |
| 17 | Dry run before installation | `helm install myapp ./myapp --dry-run --debug` |
| 18 | Get release values | `helm get values myapp -n production` |
| 19 | Get generated Kubernetes YAML | `helm get manifest myapp -n production` |

---

## 2. Helm Repository Commands

| Task | Command |
|---|---|
| Add repository | `helm repo add bitnami https://charts.bitnami.com/bitnami` |
| List repositories | `helm repo list` |
| Update repositories | `helm repo update` |
| Search charts | `helm search repo nginx` |
| Search all available charts | `helm search repo` |
| Remove repository | `helm repo remove bitnami` |

---

## 3. Helm Chart Commands

| Task | Command |
|---|---|
| Create chart | `helm create myapp` |
| Show chart information | `helm show chart ./myapp` |
| Show default values | `helm show values ./myapp` |
| Show chart README | `helm show readme ./myapp` |
| Validate chart | `helm lint ./myapp` |
| Package chart | `helm package ./myapp` |
| Update dependencies | `helm dependency update ./myapp` |
| List dependencies | `helm dependency list ./myapp` |
| Build dependencies | `helm dependency build ./myapp` |

---

## 4. Helm Values Commands

| Task | Command |
|---|---|
| Install with custom values | `helm install myapp ./myapp -f values-prod.yaml` |
| Install with a specific value | `helm install myapp ./myapp --set replicaCount=3` |
| Upgrade with values file | `helm upgrade myapp ./myapp -f values-prod.yaml` |
| Override multiple values | `helm upgrade myapp ./myapp --set replicaCount=3,image.tag=v2` |
| Get user-supplied values | `helm get values myapp` |
| Get all computed values | `helm get values myapp -a` |
| Display default chart values | `helm show values ./myapp` |

### Multiple Values Files – Priority

Suppose:

**values.yaml**
```yaml
replicaCount: 1
```

**values-prod.yaml**
```yaml
replicaCount: 5
```

**Command**
```bash
helm upgrade --install myapp ./myapp \
  -f values.yaml \
  -f values-prod.yaml
```

**Result**
```yaml
replicaCount: 5
```

**Important:** When multiple `-f` files are provided, the last file has the highest priority.

---

## 5. Helm Install and Upgrade

### Install application
```bash
helm install myapp ./myapp -n dev --create-namespace
```

### Install or upgrade application
```bash
helm upgrade --install myapp ./myapp -n dev --create-namespace
```

### Upgrade with production values
```bash
helm upgrade myapp ./myapp \
  -f values-prod.yaml \
  -n production
```

### Force a new deployment
```bash
helm upgrade myapp ./myapp \
  --set replicaCount=3 \
  -n production
```

### Verify deployment
```bash
helm status myapp -n production
helm list -n production
```

---

## 6. Helm Rollback Commands

### Check release history
```bash
helm history myapp -n production
```

### Rollback to a specific revision
```bash
helm rollback myapp 2 -n production
```

### Rollback to the previous revision
```bash
helm rollback myapp 0 -n production
```

### Verify rollback
```bash
helm status myapp -n production
helm history myapp -n production
```

**Important:**
- `helm rollback myapp 2` rolls back to revision 2.
- `helm rollback myapp 0` rolls back to the previous revision.
- Rollback creates a new release revision.
- Always check release history before rollback.

---

## 7. Helm Release Management

| Task | Command |
|---|---|
| List releases in current namespace | `helm list` |
| List releases in all namespaces | `helm list -A` |
| Check release status | `helm status myapp -n dev` |
| Check release history | `helm history myapp -n dev` |
| Get release information | `helm get all myapp -n dev` |
| Get release values | `helm get values myapp -n dev` |
| Get deployed manifest | `helm get manifest myapp -n dev` |
| Get release notes | `helm get notes myapp -n dev` |
| Uninstall release | `helm uninstall myapp -n dev` |

---

## 8. Helm Template and Debugging

### Generate Kubernetes YAML without installation
```bash
helm template myapp ./myapp
```

### Generate YAML with custom values
```bash
helm template myapp ./myapp -f values-prod.yaml
```

### Dry-run installation
```bash
helm install myapp ./myapp --dry-run --debug
```

### Dry-run upgrade
```bash
helm upgrade myapp ./myapp --dry-run --debug
```

### Validate chart
```bash
helm lint ./myapp
```

### Debug template rendering
```bash
helm template myapp ./myapp --debug
```

---

## 9. Helm Uninstallation

### Uninstall application
```bash
helm uninstall myapp -n production
```

### Verify removal
```bash
helm list -n production
```

**Note:** Uninstalling a Helm release removes the resources managed by that release, but some resources may remain depending on resource policies or Kubernetes behavior.

---

## 10. Helm Useful Flags

| Flag | Purpose | Example |
|---|---|---|
| `-n` | Specify namespace | `-n dev` |
| `-A` | All namespaces | `helm list -A` |
| `-f` | Specify values file | `-f values-prod.yaml` |
| `--set` | Override a value | `--set replicaCount=3` |
| `--create-namespace` | Create namespace if missing | `--create-namespace` |
| `--dry-run` | Simulate operation | `--dry-run` |
| `--debug` | Display debugging information | `--debug` |
| `--wait` | Wait for resources to become ready | `--wait` |
| `--timeout` | Set operation timeout | `--timeout 5m` |
| `--atomic` | Roll back failed install/upgrade | `--atomic` |
| `--version` | Specify chart version | `--version 15.9.0` |
| `--history-max` | Limit stored release revisions | `--history-max 10` |

---

## 11. Production Deployment Example

Suppose we have:
- Application: myapp
- Namespace: production
- Helm chart: ./myapp
- Values file: values-prod.yaml

### Step 1: Validate Helm chart
```bash
helm lint ./myapp
```

### Step 2: Preview Kubernetes manifests
```bash
helm template myapp ./myapp -f values-prod.yaml
```

### Step 3: Perform dry run
```bash
helm upgrade --install myapp ./myapp \
  -f values-prod.yaml \
  -n production \
  --create-namespace \
  --dry-run --debug
```

### Step 4: Deploy application
```bash
helm upgrade --install myapp ./myapp \
  -f values-prod.yaml \
  -n production \
  --create-namespace \
  --wait \
  --timeout 5m
```

### Step 5: Verify deployment
```bash
helm status myapp -n production
helm list -n production
kubectl get pods -n production
kubectl get svc -n production
```

### Step 6: Check release history
```bash
helm history myapp -n production
```

### Step 7: Rollback if deployment fails
```bash
helm rollback myapp 0 -n production
```

---

## 12. Important Helm Interview Questions

**1. What is Helm?**

Helm is a package manager for Kubernetes. It helps us install, upgrade, configure and manage Kubernetes applications using charts.

**2. What is a Helm Chart?**

A Helm chart is a collection of files that defines Kubernetes resources such as Deployments, Services and ConfigMaps.

**3. What is a Helm Release?**

A release is an installed instance of a Helm chart.

**4. What is values.yaml?**

It contains the default configuration values used by Helm templates.

**5. What is Chart.yaml?**

It contains chart metadata such as name, version and description.

**6. What is the templates directory?**

It contains Kubernetes YAML templates that Helm renders using values.

**7. What is the difference between helm install and helm upgrade?**

- `helm install` creates a new release.
- `helm upgrade` updates an existing release.

**8. What happens when an upgrade fails?**

Helm may report a failed release. We can investigate the error and use rollback to return to an earlier revision. Using `--atomic` can automatically roll back a failed upgrade.

**9. What is the difference between helm template and helm install?**

- `helm template` generates Kubernetes YAML locally without deploying it.
- `helm install` installs the rendered resources into Kubernetes.

**10. How do you manage different environments?**

We maintain separate values files:
- values-dev.yaml
- values-staging.yaml
- values-prod.yaml

**11. How do you check previous deployments?**

```bash
helm history myapp -n production
```

**12. How do you rollback a failed deployment?**

```bash
helm rollback myapp 2 -n production
```

**13. How do you check the deployed Kubernetes YAML?**

```bash
helm get manifest myapp -n production
```

**14. What is the purpose of helm lint?**

It checks a Helm chart for common errors and formatting problems.

**15. What is the purpose of helm dependency update?**

It downloads and updates the chart dependencies defined in Chart.yaml.

---

## 13. Production Best Practices

1. Always validate charts using `helm lint`.
2. Preview manifests using `helm template`.
3. Perform a dry run before production deployment.
4. Maintain separate values files for Dev, QA, Staging and Production.
5. Store Helm charts in Git.
6. Use meaningful chart and application versions.
7. Check release history before rollback.
8. Never store passwords directly in values.yaml.
9. Use Kubernetes Secrets or an external secrets manager.
10. Use `--wait` and an appropriate timeout for production deployments.
11. Use `--atomic` when automatic rollback on failure is required.
12. Monitor application health after every upgrade.
13. Keep Helm chart dependencies updated.
14. Test rollback procedures regularly.
15. Integrate Helm with Jenkins, Argo CD and GitOps workflows.

---

## 14. Quick Revision – Most Important Commands

| Command | Purpose |
|---|---|
| `helm version` | Check Helm version |
| `helm create myapp` | Create chart |
| `helm repo add` | Add repository |
| `helm repo update` | Update repositories |
| `helm install` | Install application |
| `helm upgrade` | Upgrade application |
| `helm rollback` | Rollback application |
| `helm history` | Check release history |
| `helm list -A` | List all releases |
| `helm status` | Check release status |
| `helm lint` | Validate chart |
| `helm template` | Generate Kubernetes YAML |
| `helm uninstall` | Remove release |
| `helm get values` | Get release values |
| `helm get manifest` | Get deployed manifests |

**Final Interview Tip:** For a DevOps Engineer with 5 years of experience, be ready to explain how you use Helm with Jenkins, Kubernetes, Argo CD and GitOps in a real production deployment.
