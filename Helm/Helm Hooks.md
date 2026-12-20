
# Helm Hooks – Complete Notes

## 1. What are Helm Hooks?

Helm Hooks allow us to execute Kubernetes resources at specific stages of a Helm release lifecycle.

Normally, Helm deploys Kubernetes resources such as:
- Deployment
- Service
- ConfigMap
- Secret
- Ingress

But sometimes we need to execute additional tasks before or after deployment.

Helm Hooks help automate these tasks.

### Example

Suppose we are deploying a new application version.

Before deployment, we need to:
- Check database connectivity.
- Run database migrations.
- Take a database backup.
- Validate application configuration.

Instead of doing these tasks manually, we can use Helm Hooks.

### Basic Hook Syntax

```yaml
annotations:
  "helm.sh/hook": pre-install
```

This tells Helm to execute the resource during the pre-install stage.

---

## 2. Why Do We Need Helm Hooks?

Suppose our application uses a MySQL database.

We are upgrading our application from v1.0 to v2.0.

The new application version requires a new database column.

Before deploying v2.0, we must update the database schema.

We can use a Kubernetes Job with a Helm pre-upgrade hook.

### Execution Flow

```text
             Helm Upgrade
                  |
                  v
            Pre-upgrade Hook
                  |
                  v
          Database Migration
                  |
                  v
          Migration Successful?
                  |
             Yes  |  No
              |   |
              v   v
       Update App   Upgrade Fails
              |
              v
         Post-upgrade
              |
              v
       Deployment Complete
```

### Production Use Cases

| Use Case | Hook Stage |
|---|---|
| Database migration | pre-upgrade |
| Database backup | pre-upgrade |
| Database connection check | pre-install |
| Application smoke test | post-install |
| Deployment notification | post-upgrade |
| Cleanup temporary resources | post-delete |
| Prepare rollback | pre-rollback |
| Verify old application version | post-rollback |

---

## 3. Types of Helm Hooks

| Hook | When Does It Execute? | Example |
|---|---|---|
| pre-install | Before normal installation resources | Database connection check |
| post-install | After normal installation resources | Smoke test |
| pre-upgrade | Before normal upgrade resources | Database migration |
| post-upgrade | After normal upgrade resources | Health check |
| pre-delete | Before normal release resources are deleted | Backup |
| post-delete | After normal release resources are deleted | Cleanup |
| pre-rollback | Before rollback resources are applied | Prepare rollback |
| post-rollback | After rollback resources are applied | Verify old version |
| test | When executing helm test | Application connectivity test |

### Important Differences

**pre-install vs post-install**

- pre-install: Runs before normal application resources are installed.
- post-install: Runs after normal application resources are installed.

**pre-upgrade vs post-upgrade**

- pre-upgrade: Runs before normal resources are updated.
- post-upgrade: Runs after normal resources are updated.

**pre-delete vs post-delete**

- pre-delete: Runs before normal release resources are deleted.
- post-delete: Runs after normal release resources are deleted.

---

## 4. How to Create a Helm Hook

Let's create a practical example.

We want to execute a database migration Job before installing our application.

### Step 1: Create Helm Chart

```bash
helm create myapp
```

### Step 2: Navigate to Templates

```bash
cd myapp/templates
```

### Step 3: Create Hook File

```bash
vi migration-job.yaml
```

### Step 4: Add Kubernetes Job YAML

```yaml
apiVersion: batch/v1
kind: Job

metadata:
  name: database-migration

  annotations:
    "helm.sh/hook": pre-install
    "helm.sh/hook-weight": "-5"
    "helm.sh/hook-delete-policy": before-hook-creation,hook-succeeded

spec:
  backoffLimit: 2

  template:
    spec:
      restartPolicy: Never

      containers:
        - name: migration
          image: busybox:1.36

          command:
            - sh
            - -c
            - |
              echo "Starting database migration..."
              echo "Checking database connection..."
              echo "Running migration..."
              echo "Migration completed successfully!"
```

### Step 5: Install Application

```bash
helm install myapp ./myapp -n dev --create-namespace
```

### What Happens Internally?

1. Helm starts the installation.
2. Helm identifies the pre-install hook.
3. Helm creates the migration Job.
4. Kubernetes starts the Job Pod.
5. The migration command executes.
6. Helm waits for the hook Job to complete.
7. After successful completion, Helm creates normal application resources.
8. Installation continues.

**Note:** This example only prints messages. In production, use a real migration image and actual database connection configuration.

---

## 5. Understanding Helm Hook Annotations

There are three important annotations.

### A. helm.sh/hook

Defines when the hook should execute.

Example:

```yaml
annotations:
  "helm.sh/hook": pre-install
```

Other examples:

```yaml
"helm.sh/hook": post-install
```

```yaml
"helm.sh/hook": pre-upgrade
```

```yaml
"helm.sh/hook": post-upgrade
```

### B. helm.sh/hook-weight

Controls the execution order of multiple hooks belonging to the same event.

Example:

```yaml
annotations:
  "helm.sh/hook": pre-install
  "helm.sh/hook-weight": "-5"
```

Suppose we have three hooks:

| Hook | Weight | Execution Order |
|---|---:|---:|
| Database check | -10 | 1 |
| Database migration | -5 | 2 |
| Configuration validation | 0 | 3 |

**Rule:** Lower weight executes first.

If weights are equal, Helm uses resource kind and name as tie-breakers.

### C. helm.sh/hook-delete-policy

Controls when Helm deletes hook resources.

| Policy | Meaning |
|---|---|
| before-hook-creation | Delete the previous hook resource before creating it again |
| hook-succeeded | Delete the hook resource after successful execution |
| hook-failed | Delete the hook resource after failed execution |

Example:

```yaml
annotations:
  "helm.sh/hook": pre-install
  "helm.sh/hook-delete-policy": before-hook-creation,hook-succeeded
```

This means:

1. Remove the previous hook resource before creating another one.
2. Delete the hook resource after successful execution.
3. Keep the failed Job for investigation unless another cleanup mechanism removes it.

**Important:** If no deletion policy is specified, Helm defaults to before-hook-creation. Hook resources are managed separately from normal release resources.

---

## 6. Multiple Helm Hooks – Execution Priority

Suppose we have three Jobs that must execute before application installation.

### Job 1 – Database Connection Check

```yaml
metadata:
  name: database-check
  annotations:
    "helm.sh/hook": pre-install
    "helm.sh/hook-weight": "-10"
```

### Job 2 – Database Migration

```yaml
metadata:
  name: database-migration
  annotations:
    "helm.sh/hook": pre-install
    "helm.sh/hook-weight": "-5"
```

### Job 3 – Configuration Validation

```yaml
metadata:
  name: config-validation
  annotations:
    "helm.sh/hook": pre-install
    "helm.sh/hook-weight": "0"
```

### Execution Order

```text
helm install myapp
       |
       v
Database Check (-10)
       |
       v
Database Migration (-5)
       |
       v
Configuration Validation (0)
       |
       v
Normal Kubernetes Resources
       |
       v
Application Deployment
```

**Important:** All three Jobs must be valid Kubernetes resources. The snippets above only show their metadata.

---

## 7. Practical Example – Database Migration Before Upgrade

This is one of the most important production use cases.

### Scenario

Your application is currently running with version v1.0.

The development team releases version v2.0.

However, version v2.0 requires a new database column.

Before upgrading the application, we must update the database schema.

### Step 1: Existing Application

```yaml
image:
  repository: myapp
  tag: "v1.0"
```

### Step 2: New Application Version

```yaml
image:
  repository: myapp
  tag: "v2.0"
```

### Step 3: Create Migration Job

Create `templates/migration-job.yaml`.

```yaml
apiVersion: batch/v1
kind: Job

metadata:
  name: database-migration

  annotations:
    "helm.sh/hook": pre-upgrade
    "helm.sh/hook-weight": "-5"
    "helm.sh/hook-delete-policy": before-hook-creation,hook-succeeded

spec:
  backoffLimit: 2
  activeDeadlineSeconds: 300

  template:
    spec:
      restartPolicy: Never

      containers:
        - name: migration
          image: myapp-migration:v2.0

          command:
            - sh
            - -c
            - |
              echo "Connecting to database..."
              echo "Running database migration..."
              echo "Migration completed!"
```

### Step 4: Run Helm Upgrade

```bash
helm upgrade myapp ./myapp \
  -f values-prod.yaml \
  -n production
```

### Execution Flow

```text
           Helm Upgrade
                 |
                 v
        Detect pre-upgrade hook
                 |
                 v
          Create Migration Job
                 |
                 v
        Execute Database Migration
                 |
                 v
          Migration Completed?
                 |
            Yes  |  No
             |   |
             v   v
      Update App   Upgrade Fails
       to v2.0     (Investigate)
             |
             v
        Post-upgrade
             |
             v
       Deployment Complete
```

### Production Understanding

Why do we use pre-upgrade?

Because the new application may require database changes before it can work correctly.

The migration must complete before Helm applies normal upgraded resources.

**Important:** A failed pre-upgrade hook causes the Helm upgrade to fail, but it does not automatically undo database changes that the hook already performed. Use backward-compatible migrations and a tested recovery plan.

---

## 8. Helm Test Hook

Helm also supports test hooks.

They allow us to execute tests against an installed release.

Suppose we have deployed an Nginx application. We want to verify that the Service is accessible.

Create:

`templates/tests/test-connection.yaml`

```yaml
apiVersion: v1
kind: Pod

metadata:
  name: "{{ .Release.Name }}-test-connection"

  annotations:
    "helm.sh/hook": test

spec:
  containers:
    - name: wget
      image: busybox:1.36

      command:
        - wget
        - -q
        - -O
        - /dev/null
        - http://myapp:80

  restartPolicy: Never
```

Run the test:

```bash
helm test myapp -n dev
```

Check the result:

```bash
kubectl get pods -n dev
```

### What Happens?

1. Helm identifies the test hook.
2. Helm creates the test Pod.
3. The Pod attempts to access the application.
4. If the request succeeds, the test passes.
5. If the request fails, the test fails.

**Note:** Replace myapp with your actual Kubernetes Service name. The example assumes the Service is accessible on port 80.

---

## 9. Helm Hooks vs Kubernetes Jobs

Many beginners get confused between Helm Hooks and Kubernetes Jobs.

They are not the same thing.

| Feature | Helm Hook | Kubernetes Job |
|---|---|---|
| What is it? | Helm lifecycle mechanism | Kubernetes workload resource |
| Purpose | Execute tasks at Helm lifecycle events | Run tasks to completion |
| Execution | Triggered by Helm events | Managed by Kubernetes |
| Example | pre-upgrade | Database migration |
| Can use Job? | Yes | It is itself a Job |
| Requires Helm? | Yes, for hook execution | No |

**Remember:** A Kubernetes Job can be used as a Helm Hook, but every Kubernetes Job is not automatically a Helm Hook.

---

## 10. Helm Hook Troubleshooting

### Scenario 1: Pre-install Hook Failed

Check release status:

```bash
helm status myapp -n dev
```

Check Jobs:

```bash
kubectl get jobs -n dev
```

Check Pods:

```bash
kubectl get pods -n dev
```

Check Job details:

```bash
kubectl describe job database-migration -n dev
```

Check logs:

```bash
kubectl logs job/database-migration -n dev
```

Possible reasons:

- Database is unavailable.
- Incorrect database credentials.
- Docker image does not exist.
- Migration script has an error.
- Insufficient Kubernetes permissions.

Solution:

1. Run helm lint.
2. Run helm template.
3. Check Kubernetes events.
4. Fix the root cause.
5. Retry installation.

### Scenario 2: Hook Job Is Stuck

Check:

```bash
kubectl get jobs -n dev

kubectl get pods -n dev

kubectl describe pod <pod-name> -n dev

kubectl logs <pod-name> -n dev
```

Possible reasons:

- ImagePullBackOff.
- CrashLoopBackOff.
- Database connection timeout.
- Resource limits.
- Job is taking too long.

### Scenario 3: Hook Job Is Not Deleted

Check its annotations:

```bash
kubectl get job database-migration -n dev -o yaml
```

Look for:

```yaml
annotations:
  helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded
```

If the Job failed, hook-succeeded will not remove it.

You can manually delete it after investigation:

```bash
kubectl delete job database-migration -n dev
```

---

## 11. Production Best Practices

1. Use Helm Hooks only when you need lifecycle-specific execution.
2. Use Kubernetes Jobs for database migrations and other one-time tasks.
3. Use hook weights when multiple hooks need a specific execution order.
4. Configure hook deletion policies to prevent unnecessary resource accumulation.
5. Set appropriate Job backoffLimit values.
6. Set activeDeadlineSeconds to prevent Jobs from running forever.
7. Use Kubernetes Secrets or an external secrets manager for credentials.
8. Monitor hook Job logs.
9. Make database migrations safe to retry.
10. Design migrations to support both old and new application versions when possible.
11. Test hooks in development and staging before production.
12. Do not depend on hooks for critical cleanup that must happen even when the release operation fails.
13. Remember that uninstalling a release does not automatically delete all hook-created resources.
14. Use helm test to verify application connectivity after deployment.

---

## 12. Important Helm Hooks Interview Questions

### Q1. What are Helm Hooks?

Helm Hooks allow us to execute Kubernetes resources at specific stages of a Helm release lifecycle.

### Q2. Why do we need Helm Hooks?

We use them to execute tasks such as database migrations, backups, validations and application tests during deployment.

### Q3. What is a pre-install hook?

It executes before normal application resources are installed.

### Q4. What is a post-install hook?

It executes after normal application resources are installed.

### Q5. What is the difference between pre-upgrade and post-upgrade?

- Pre-upgrade runs before normal resource updates.
- Post-upgrade runs after normal resource updates.

### Q6. What is hook-weight?

It controls the execution order of multiple hooks belonging to the same event. Lower weights execute first.

### Q7. What is hook-delete-policy?

It defines when Helm should delete hook-created resources.

### Q8. Can we use Kubernetes Jobs as Helm Hooks?

Yes. Database migration Jobs are a common example.

### Q9. What happens if a pre-upgrade hook fails?

The Helm upgrade fails, and Helm does not proceed with the normal upgrade resources. Any side effects already performed by the hook may remain.

### Q10. How do you troubleshoot a failed Helm Hook?

I check Helm release status, release history, Kubernetes Job status, Pod events and container logs. Then I identify the root cause and fix or retry the operation.

### Q11. Are Helm Hook resources automatically managed like normal release resources?

No. Hook resources are managed separately from ordinary release resources. We should configure their cleanup policies.

### Q12. What is a Helm Test Hook?

It is a hook used to run tests against an installed Helm release using helm test.

---

## 13. Quick Revision – Helm Hook Commands

| Task | Command |
|---|---|
| Install application | `helm install myapp ./myapp -n dev` |
| Upgrade application | `helm upgrade myapp ./myapp -n dev` |
| Run Helm tests | `helm test myapp -n dev` |
| Check release status | `helm status myapp -n dev` |
| Check release history | `helm history myapp -n dev` |
| List Jobs | `kubectl get jobs -n dev` |
| Check Job details | `kubectl describe job <job-name> -n dev` |
| Check Job logs | `kubectl logs job/<job-name> -n dev` |
| Delete a Job | `kubectl delete job <job-name> -n dev` |
| Preview templates | `helm template myapp ./myapp` |

---

## 14. Practical Assignments

### Assignment 1: Basic Helm Hook

1. Create a Helm chart called hook-demo.
2. Create a Kubernetes Job.
3. Add the pre-install hook annotation.
4. Install the chart.
5. Check whether the Job executes before normal resources.

### Assignment 2: Hook Weight

Create three Jobs:

- Job 1: Weight -10
- Job 2: Weight -5
- Job 3: Weight 0

Use the same pre-install event.

Observe their execution order.

### Assignment 3: Database Migration

1. Create a migration Job.
2. Configure it as a pre-upgrade hook.
3. Upgrade your application.
4. Check the Job logs.
5. Verify that the migration completes before the normal upgrade proceeds.

### Assignment 4: Helm Test

1. Deploy an Nginx application.
2. Create a test Pod.
3. Add the helm.sh/hook: test annotation.
4. Execute helm test.
5. Verify the result.

### Assignment 5: Troubleshooting

1. Create a Job with an invalid image.
2. Configure it as a pre-install hook.
3. Try installing the chart.
4. Observe the failure.
5. Check Job and Pod events.
6. Fix the image.
7. Retry the installation.

---

## 15. Final Interview Explanation

**Question: Explain Helm Hooks with a real production example.**

**Answer:**

Helm Hooks are used to execute specific Kubernetes resources at different stages of a Helm release lifecycle.

In our production environment, we can use a pre-upgrade hook to execute a database migration Job before deploying a new application version.

For example, when developers release a new version, Jenkins triggers the Helm upgrade command.

Before updating the application resources, Helm executes the pre-upgrade migration Job.

The Job connects to the database and performs the required schema changes.

Once the Job completes successfully, Helm continues with the normal application upgrade.

After deployment, we can use a post-upgrade hook or Helm test to verify the application.

This helps automate deployment-related tasks and reduces manual intervention.

---

**End of Helm Hooks Notes**
