# Karpenter – Complete Notes for Beginners and DevOps Interviews

**Level:** Beginner to Advanced  
**Technology:** Kubernetes, AWS EKS, EC2, Helm  
**Purpose:** Learning, Practical Implementation and Interview Preparation

---

# Table of Contents

1. Introduction to Karpenter
2. Why Do We Need Karpenter?
3. How Karpenter Works
4. Karpenter Architecture
5. Important Karpenter Components
6. NodePool
7. EC2NodeClass
8. NodeClaim
9. Karpenter Provisioning Workflow
10. How Karpenter Selects EC2 Instances
11. Karpenter Scaling Types
12. Consolidation
13. Spot and On-Demand Instances
14. Karpenter vs Cluster Autoscaler
15. Karpenter vs HPA
16. Karpenter Installation Prerequisites
17. Karpenter Installation on AWS EKS
18. NodePool YAML Configuration
19. EC2NodeClass YAML Configuration
20. Practical Karpenter Project
21. Important Karpenter Commands
22. Karpenter Troubleshooting
23. Production Best Practices
24. Monitoring and Logging
25. Real-Time Production Scenarios
26. Important Interview Questions and Answers
27. Quick Revision Notes
28. Learning Roadmap
29. Official Documentation

---

# 1. Introduction to Karpenter

## What is Karpenter?

Karpenter is an open-source Kubernetes Node Autoscaler.

It automatically provisions and manages Kubernetes worker nodes based on the resource requirements of Pods.

In AWS EKS, Karpenter automatically creates and terminates EC2 instances based on application workload requirements.

### Simple Explanation

Imagine we have an EKS cluster with two worker nodes.

Suddenly, application traffic increases and Kubernetes needs five additional Pods.

However, the existing worker nodes don't have enough CPU and memory resources.

What happens?

1. Kubernetes tries to schedule the Pods.
2. Existing nodes don't have enough resources.
3. Pods remain in Pending state.
4. Karpenter detects the unschedulable Pods.
5. Karpenter checks CPU, memory and scheduling requirements.
6. Karpenter selects a suitable EC2 instance.
7. Karpenter launches a new EC2 instance.
8. The new EC2 instance joins the Kubernetes cluster.
9. Kubernetes schedules the pending Pods.

We don't need to manually create EC2 instances.

Karpenter handles node provisioning automatically.

### Important Points

- Karpenter is a Kubernetes Node Autoscaler.
- It is commonly used with AWS EKS.
- It automatically provisions EC2 worker nodes.
- It supports Spot and On-Demand instances.
- It supports node consolidation.
- It helps improve infrastructure utilization.
- It helps reduce AWS infrastructure costs.

---

# 2. Why Do We Need Karpenter?

Before Karpenter, organizations commonly used Cluster Autoscaler for Kubernetes node scaling.

Cluster Autoscaler generally works with predefined node groups.

Karpenter provides a different approach.

### Problems Without Karpenter

1. Manual worker node management.
2. Need to configure and maintain node groups.
3. Need to plan instance types.
4. Scaling may involve selecting and expanding a suitable node group.
5. Different applications may need different instance configurations.

### Benefits of Karpenter

1. Automatically provisions worker nodes.
2. Selects suitable EC2 instance types.
3. Supports multiple instance families.
4. Supports Spot and On-Demand instances.
5. Removes unnecessary worker nodes.
6. Supports consolidation.
7. Reduces manual infrastructure management.

### Without Karpenter vs With Karpenter

| Without Karpenter | With Karpenter |
|---|---|
| Manual node management or another autoscaler | Automatic node provisioning |
| Requires capacity planning | Responds to Pod scheduling requirements |
| Uses configured node groups with Cluster Autoscaler | Can provision nodes without predefined node groups |
| Instance options depend on configured node groups | Flexible instance selection |
| Separate cost optimization may be required | Built-in consolidation capabilities |

---

# 3. How Does Karpenter Work?

Let's understand a real-world example.

Suppose we have:

- EKS cluster
- 2 worker nodes
- 5 running Pods
- 5 new Pods arriving

Existing nodes don't have enough resources to accommodate all the new Pods.

### Step-by-Step Workflow

**Step 1: Application creates new Pods**

A Deployment increases its replicas from 5 to 10.

**Step 2: Kubernetes Scheduler checks available resources**

The scheduler checks whether existing nodes can accommodate the new Pods.

**Step 3: Pods become unschedulable**

Some Pods remain in Pending state because no suitable node has enough resources.

**Step 4: Karpenter detects unschedulable Pods**

Karpenter watches Kubernetes scheduling requirements.

**Step 5: Karpenter checks NodePool**

It checks which instance types, architectures and capacity types are allowed.

**Step 6: Karpenter checks EC2NodeClass**

It checks AWS-specific settings such as AMI, IAM role, subnet and security groups.

**Step 7: Karpenter creates NodeClaim**

NodeClaim represents the request for a new worker node.

**Step 8: AWS launches an EC2 instance**

Karpenter requests the required infrastructure.

**Step 9: EC2 instance joins EKS**

The new EC2 instance registers as a Kubernetes worker node.

**Step 10: Pods get scheduled**

The Kubernetes scheduler places the pending Pods on the new node.

### Important Point

Karpenter primarily reacts to unschedulable Pods.

It does not normally create worker nodes just because CPU utilization crosses 80% or 90%.

Pod resource requests and scheduling constraints are important.

---

# 4. Karpenter Architecture

Karpenter architecture contains four important components.

1. Karpenter Controller
2. NodePool
3. EC2NodeClass
4. NodeClaim

### Architecture Flow

```text
                 Application
                      |
                      |
                Kubernetes Pods
                      |
                      |
               Kubernetes Scheduler
                      |
                      |
             Pods Cannot Be Scheduled
                      |
                      |
              Karpenter Controller
                      |
             ---------------------
             |                   |
             |                   |
          NodePool          EC2NodeClass
             |                   |
             |                   |
       Node Requirements     AWS Settings
             |                   |
             ---------------------
                      |
                      |
                  NodeClaim
                      |
                      |
                 AWS EC2 API
                      |
                      |
                New EC2 Instance
                      |
                      |
              Kubernetes Worker Node
                      |
                      |
                Pods Running
```

---

# 5. Important Karpenter Components

## 5.1 Karpenter Controller

The Controller is the main brain of Karpenter.

It runs inside the Kubernetes cluster as a Deployment.

### Responsibilities

- Watches Kubernetes Pods.
- Detects unschedulable Pods.
- Checks CPU and memory requests.
- Selects suitable EC2 instance types.
- Creates NodeClaims.
- Requests new EC2 capacity.
- Monitors worker nodes.
- Performs consolidation.
- Handles node disruption and cleanup.

### Check Controller Pods

```bash
kubectl get pods -n kube-system | grep karpenter
```

### Check Controller Logs

```bash
kubectl logs -n kube-system deployment/karpenter
```

## 5.2 NodePool

NodePool defines the rules and requirements for worker nodes.

Think of NodePool as a configuration that tells Karpenter:

- Which EC2 instance types are allowed?
- Which CPU architecture is allowed?
- Which operating system is allowed?
- Should it use Spot or On-Demand?
- What is the maximum CPU capacity?
- When should nodes be considered for consolidation?
- What is the node expiration time?

Example:

```yaml
apiVersion: karpenter.sh/v1
kind: NodePool

metadata:
  name: default

spec:
  template:
    spec:
      requirements:
        - key: kubernetes.io/arch
          operator: In
          values: ["amd64"]

        - key: kubernetes.io/os
          operator: In
          values: ["linux"]

        - key: karpenter.sh/capacity-type
          operator: In
          values: ["on-demand"]

        - key: karpenter.k8s.aws/instance-category
          operator: In
          values: ["t", "m", "c"]

      nodeClassRef:
        group: karpenter.k8s.aws
        kind: EC2NodeClass
        name: default

      expireAfter: 720h

  limits:
    cpu: "100"

  disruption:
    consolidationPolicy: WhenEmptyOrUnderutilized
    consolidateAfter: 1m
```

### NodePool Configuration Explanation

| Configuration | Meaning |
|---|---|
| requirements | Defines allowed node properties |
| kubernetes.io/arch | CPU architecture |
| kubernetes.io/os | Operating system |
| capacity-type | Spot or On-Demand |
| instance-category | Allowed EC2 instance families |
| nodeClassRef | Connects NodePool to EC2NodeClass |
| expireAfter | Maximum node lifetime |
| limits.cpu | Maximum CPU capacity for this NodePool |
| consolidationPolicy | Controls consolidation behavior |
| consolidateAfter | Wait before considering consolidation |

**Important:** `720h` means 720 hours, which equals 30 days.

## 5.3 EC2NodeClass

EC2NodeClass defines AWS-specific configurations.

It tells Karpenter how to create EC2 instances.

### Important Configurations

1. IAM role
2. AMI selection
3. Subnet selection
4. Security group selection
5. EBS volume configuration
6. Instance metadata options

Example:

```yaml
apiVersion: karpenter.k8s.aws/v1
kind: EC2NodeClass

metadata:
  name: default

spec:
  role: KarpenterNodeRole-my-cluster

  amiSelectorTerms:
    - alias: al2023@v20240807

  subnetSelectorTerms:
    - tags:
        karpenter.sh/discovery: my-cluster

  securityGroupSelectorTerms:
    - tags:
        karpenter.sh/discovery: my-cluster
```

### EC2NodeClass Explanation

| Field | Purpose |
|---|---|
| role | IAM role assigned to EC2 worker nodes |
| amiSelectorTerms | Selects EC2 AMI |
| subnetSelectorTerms | Finds suitable subnets |
| securityGroupSelectorTerms | Finds security groups |

The AMI alias is an example. Use an alias supported by your installed Karpenter version.

## 5.4 NodeClaim

NodeClaim represents a request to provision a new Kubernetes worker node.

### Workflow

1. Karpenter detects unschedulable Pods.
2. It checks NodePool and EC2NodeClass.
3. It creates a NodeClaim.
4. AWS launches an EC2 instance.
5. The EC2 instance joins EKS.
6. NodeClaim becomes Ready.

### Check NodeClaims

```bash
kubectl get nodeclaims
```

### Describe NodeClaim

```bash
kubectl describe nodeclaim <nodeclaim-name>
```

### Remember These Components

| Component | Easy Meaning |
|---|---|
| Controller | Brain of Karpenter |
| NodePool | Worker node rules |
| EC2NodeClass | AWS infrastructure configuration |
| NodeClaim | Request for a new node |

---

# 6. How Does Karpenter Select an EC2 Instance?

Karpenter does not randomly select an EC2 instance.

It checks the Pod requirements and NodePool configuration.

### Example Pod Configuration

```yaml
resources:
  requests:
    cpu: "2"
    memory: "4Gi"
```

This Pod requests:

- 2 CPU cores
- 4 GiB memory

If existing nodes cannot accommodate this Pod, Karpenter checks the available instance types.

### Karpenter Checks

1. CPU requirement
2. Memory requirement
3. Instance type
4. CPU architecture
5. Availability Zone
6. Node selectors
7. Taints and tolerations
8. Pod affinity and anti-affinity
9. Pod topology spread constraints

Karpenter chooses a suitable instance that satisfies the requirements.

### Important Interview Point

Karpenter primarily works with Kubernetes resource requests and scheduling constraints, not actual CPU utilization percentages.

For example:

A node can show 90% CPU usage in Grafana, but if all Pods are already scheduled, high CPU usage alone does not trigger Karpenter to create another node.

---

# 7. Karpenter Scaling Types

Karpenter mainly performs two important activities.

## 7.1 Scale Out

Scale out means increasing the number of worker nodes.

Example:

Before:

```text
EKS Cluster

Node 1
  ├── Pod 1
  ├── Pod 2
  └── Pod 3

Node 2
  ├── Pod 4
  └── Pod 5
```

New Pods arrive:

```text
Pod 6
Pod 7
Pod 8
Pod 9
```

Existing nodes don't have enough capacity.

Karpenter launches a new node:

```text
EKS Cluster

Node 1
  ├── Pod 1
  ├── Pod 2
  └── Pod 3

Node 2
  ├── Pod 4
  └── Pod 5

Node 3 (NEW)
  ├── Pod 6
  ├── Pod 7
  ├── Pod 8
  └── Pod 9
```

## 7.2 Scale In

Scale in means reducing the number of worker nodes.

Example:

Before:

```text
Node 1 - 4 Pods
Node 2 - 3 Pods
Node 3 - 0 Pods
```

Node 3 is empty.

Karpenter can remove Node 3 to reduce infrastructure costs.

It can also move workloads from underutilized nodes to fewer nodes if scheduling and disruption constraints allow it.

---

# 8. Karpenter Consolidation

Consolidation is a very important Karpenter feature.

Consolidation means optimizing the number of worker nodes to reduce infrastructure costs.

### Consolidation Activities

1. Delete empty nodes.
2. Delete underutilized nodes when workloads can fit elsewhere.
3. Replace expensive nodes with cheaper suitable nodes.

### Example

Before consolidation:

| Node | Pods |
|---|---:|
| Node 1 | 2 |
| Node 2 | 2 |
| Node 3 | 1 |
| Node 4 | 0 |

After consolidation, assuming workloads can fit safely:

| Node | Pods |
|---|---:|
| Node 1 | 3 |
| Node 2 | 2 |
| Node 3 | Removed |
| Node 4 | Removed |

### Benefits

- Reduces AWS EC2 costs.
- Improves resource utilization.
- Removes unnecessary infrastructure.
- Helps optimize worker node capacity.

### Consolidation Configuration

```yaml
disruption:
  consolidationPolicy: WhenEmptyOrUnderutilized
  consolidateAfter: 1m
```

### Consolidation Policies

| Policy | Meaning |
|---|---|
| WhenEmpty | Consider only empty nodes |
| WhenEmptyOrUnderutilized | Consider empty and underutilized nodes |

**Important:** Consolidation does not depend only on CPU utilization shown in CloudWatch or Grafana. Karpenter evaluates scheduling feasibility, Pod requests, constraints and cost.

---

# 9. Spot and On-Demand Instances

Karpenter supports different EC2 capacity types.

## 9.1 On-Demand Instances

You pay for EC2 compute based on On-Demand pricing.

### Advantages

- No Spot capacity reclamation interruptions.
- Suitable for critical applications.
- More predictable availability.

## 9.2 Spot Instances

Spot Instances use spare AWS EC2 capacity at a discounted price.

### Advantages

- Lower infrastructure costs.
- Useful for batch jobs.
- Suitable for fault-tolerant applications.

### Disadvantages

- AWS can interrupt Spot Instances.
- Applications must tolerate interruptions.
- Workloads may need to be rescheduled.

### NodePool Configuration

```yaml
requirements:
  - key: karpenter.sh/capacity-type
    operator: In
    values:
      - spot
      - on-demand
```

### Spot vs On-Demand

| Workload | Suggested Capacity |
|---|---|
| Production critical API | On-Demand |
| Development environment | Spot |
| Batch processing | Spot |
| Fault-tolerant workers | Spot |

For production Spot workloads, configure interruption handling and application resilience.

---

# 10. Karpenter vs Cluster Autoscaler

This is a very common DevOps interview question.

| Feature | Karpenter | Cluster Autoscaler |
|---|---|---|
| Main purpose | Node provisioning | Node group scaling |
| Creates EC2 instances | Yes | Through node groups |
| Requires predefined node groups | No | Generally yes |
| Instance selection | Flexible | Based on node group configuration |
| Consolidation | Yes | Supports scale-down |
| Spot support | Yes | Yes, through node groups |
| AWS EKS support | Yes | Yes |

### Simple Explanation

Cluster Autoscaler:

- Checks unschedulable Pods.
- Finds suitable configured node groups.
- Increases node group size.
- Adds worker nodes.

Karpenter:

- Checks unschedulable Pods.
- Evaluates NodePool requirements.
- Selects suitable EC2 capacity.
- Creates worker nodes directly.

---

# 11. Karpenter vs HPA

Do not confuse these two.

| Feature | HPA | Karpenter |
|---|---|---|
| Main purpose | Pod scaling | Node provisioning |
| Scales Pods | Yes | No |
| Scales EC2 nodes | No | Yes |
| CPU-based scaling | Yes, when configured | Not directly |
| Works with EKS | Yes | Yes |

### Real-Time Production Example

Suppose an application receives more traffic.

1. User traffic increases.
2. HPA detects increased CPU utilization.
3. HPA increases Pod replicas from 3 to 10.
4. Existing nodes don't have enough resources.
5. New Pods remain Pending.
6. Karpenter detects unschedulable Pods.
7. Karpenter creates additional EC2 instances.
8. Kubernetes schedules the new Pods.

### Architecture

```text
            User Traffic
                 |
                 |
            Application
                 |
                 |
                HPA
                 |
                 |
          Increase Pod Replicas
                 |
                 |
        Existing Nodes Have
          Insufficient Capacity
                 |
                 |
              Karpenter
                 |
                 |
         Create New EC2 Nodes
                 |
                 |
           Pods Get Scheduled
```

### Important Point

- HPA scales Pods.
- Karpenter provisions nodes.
- Cluster Autoscaler scales node groups.

---

# 12. Karpenter Installation Prerequisites

Before installing Karpenter, prepare the following:

| Requirement | Purpose |
|---|---|
| AWS Account | Create AWS infrastructure |
| EKS Cluster | Kubernetes cluster |
| AWS CLI | Manage AWS resources |
| kubectl | Manage Kubernetes resources |
| Helm | Install Karpenter |
| IAM Role | Provide AWS permissions |
| VPC | Networking |
| Subnets | Place EC2 instances |
| Security Groups | Network security |

### Installation Architecture

```text
AWS Account
    |
    |
VPC
    |
    |
EKS Cluster
    |
    |
Karpenter Controller
    |
    |
NodePool + EC2NodeClass
    |
    |
AWS EC2 Instances
```

---

# 13. Karpenter Installation on AWS EKS

The following is the general installation workflow.

**Note:** This is a learning template. The IAM policies, EKS access configuration, node role authorization, networking and interruption queue must also be configured according to the selected Karpenter release.

## Step 1: Check AWS CLI

```bash
aws --version
```

## Step 2: Check kubectl

```bash
kubectl version --client
```

## Step 3: Check Helm

```bash
helm version
```

## Step 4: Configure EKS Access

```bash
aws eks update-kubeconfig \
  --region ap-south-1 \
  --name my-cluster
```

## Step 5: Check EKS Nodes

```bash
kubectl get nodes
```

## Step 6: Install Karpenter Using Helm

Use a compatible Karpenter version and its matching installation configuration.

```bash
helm upgrade --install karpenter \
  oci://public.ecr.aws/karpenter/karpenter \
  --namespace kube-system \
  --create-namespace \
  --version <KARPENTER_VERSION> \
  --set settings.clusterName=my-cluster \
  --set settings.clusterEndpoint=<EKS_API_ENDPOINT> \
  --set serviceAccount.annotations.eks\\.amazonaws\\.com/role-arn=<KARPENTER_CONTROLLER_ROLE_ARN>
```

Replace:

- `<KARPENTER_VERSION>` with the selected release.
- `<EKS_API_ENDPOINT>` with the EKS API endpoint.
- `<KARPENTER_CONTROLLER_ROLE_ARN>` with the controller IAM role ARN.

## Step 7: Check Karpenter Pods

```bash
kubectl get pods -n kube-system
```

## Step 8: Check Controller Logs

```bash
kubectl logs -n kube-system deployment/karpenter
```

---

# 14. NodePool YAML Configuration

Create a file:

```bash
vi nodepool.yaml
```

Example:

```yaml
apiVersion: karpenter.sh/v1
kind: NodePool

metadata:
  name: default

spec:
  template:
    spec:

      requirements:

        - key: kubernetes.io/arch
          operator: In
          values:
            - amd64

        - key: kubernetes.io/os
          operator: In
          values:
            - linux

        - key: karpenter.sh/capacity-type
          operator: In
          values:
            - on-demand

        - key: karpenter.k8s.aws/instance-category
          operator: In
          values:
            - t
            - m
            - c

      nodeClassRef:
        group: karpenter.k8s.aws
        kind: EC2NodeClass
        name: default

      expireAfter: 720h

  limits:
    cpu: "100"

  disruption:
    consolidationPolicy: WhenEmptyOrUnderutilized
    consolidateAfter: 1m
```

Apply:

```bash
kubectl apply -f nodepool.yaml
```

Check:

```bash
kubectl get nodepools
```

Describe:

```bash
kubectl describe nodepool default
```

---

# 15. EC2NodeClass YAML Configuration

Create a file:

```bash
vi ec2nodeclass.yaml
```

Example:

```yaml
apiVersion: karpenter.k8s.aws/v1
kind: EC2NodeClass

metadata:
  name: default

spec:

  role: KarpenterNodeRole-my-cluster

  amiSelectorTerms:
    - alias: al2023@v20240807

  subnetSelectorTerms:
    - tags:
        karpenter.sh/discovery: my-cluster

  securityGroupSelectorTerms:
    - tags:
        karpenter.sh/discovery: my-cluster
```

Apply:

```bash
kubectl apply -f ec2nodeclass.yaml
```

Check:

```bash
kubectl get ec2nodeclasses
```

Describe:

```bash
kubectl describe ec2nodeclass default
```

**Important:** The example AMI alias and role must be valid for your Karpenter release and AWS environment. Ensure your discovery tags exist on the intended resources.

---

# 16. Practical Karpenter Project

Let's understand how to test automatic node provisioning.

### Scenario

We have:

- AWS EKS cluster.
- Karpenter installed.
- NodePool configured.
- EC2NodeClass configured.
- Application requiring additional CPU and memory.

### Step 1: Create Nginx Deployment

Create a file:

```bash
vi nginx.yaml
```

Add:

```yaml
apiVersion: apps/v1
kind: Deployment

metadata:
  name: nginx-app

spec:
  replicas: 5

  selector:
    matchLabels:
      app: nginx

  template:
    metadata:
      labels:
        app: nginx

    spec:
      containers:
        - name: nginx
          image: nginx:latest

          resources:
            requests:
              cpu: "2"
              memory: "2Gi"
```

### Step 2: Deploy Application

```bash
kubectl apply -f nginx.yaml
```

### Step 3: Check Pods

```bash
kubectl get pods -o wide
```

### Step 4: Check Pod Details

```bash
kubectl describe pod <pod-name>
```

Look for scheduling events such as:

```text
FailedScheduling
Insufficient cpu
Insufficient memory
```

### Step 5: Check Karpenter Logs

```bash
kubectl logs -n kube-system \
  deployment/karpenter \
  --tail=100
```

### Step 6: Check NodeClaims

```bash
kubectl get nodeclaims
```

### Step 7: Check Worker Nodes

```bash
kubectl get nodes -w
```

If existing nodes cannot accommodate the Pods and the NodePool permits a suitable configuration, Karpenter should provision additional capacity.

**Important:** Five Pods requesting 2 CPU each require a total of 10 CPU. Actual node count depends on existing allocatable capacity, instance choices and scheduling constraints.

---

# 17. Important Karpenter Commands

| Command | Purpose |
|---|---|
| `kubectl get nodes` | Check worker nodes |
| `kubectl get pods -n kube-system` | Check Karpenter Pods |
| `kubectl get nodepools` | List NodePools |
| `kubectl get ec2nodeclasses` | List EC2NodeClasses |
| `kubectl get nodeclaims` | List NodeClaims |
| `kubectl describe nodepool default` | Inspect NodePool |
| `kubectl describe ec2nodeclass default` | Inspect EC2NodeClass |
| `kubectl describe nodeclaim NAME` | Inspect NodeClaim |
| `kubectl get events -A` | Check cluster events |
| `kubectl top nodes` | Check node utilization |
| `kubectl top pods -A` | Check Pod utilization |

### Watch Worker Nodes

```bash
kubectl get nodes -w
```

### Watch NodeClaims

```bash
kubectl get nodeclaims -w
```

### Watch Pods

```bash
kubectl get pods -A -w
```

### Check Karpenter Logs

```bash
kubectl logs -n kube-system deployment/karpenter --tail=100
```

---

# 18. Karpenter Troubleshooting

## Issue 1: Pods Are Pending, but Karpenter Is Not Creating Nodes

### Possible Reasons

1. NodePool is not configured correctly.
2. EC2NodeClass is not Ready.
3. IAM permissions are missing.
4. No suitable instance type is available.
5. Subnet tags are incorrect.
6. Security group configuration is incorrect.
7. Pod scheduling constraints cannot be satisfied.
8. NodePool limits have been reached.

### Troubleshooting Commands

```bash
kubectl get pods -A

kubectl get nodepools

kubectl get ec2nodeclasses

kubectl get nodeclaims

kubectl describe pod <pod-name>

kubectl logs -n kube-system deployment/karpenter
```

## Issue 2: NodeClaim Is Created, but EC2 Instance Is Not Launching

### Possible Reasons

- IAM permission issue.
- EC2 quota exceeded.
- Insufficient Spot capacity.
- Incorrect subnet configuration.
- Unsupported instance type.
- AWS capacity availability issue.

### Troubleshooting

```bash
kubectl describe nodeclaim <nodeclaim-name>
```

Also check AWS EC2 events and Karpenter controller logs.

## Issue 3: EC2 Instance Launches, but Kubernetes Node Is Not Ready

### Possible Reasons

- Incorrect node IAM role.
- Node cannot connect to the EKS API endpoint.
- Security group issue.
- Network configuration issue.
- Bootstrap or AMI configuration issue.
- Incorrect EKS node authorization.

### Troubleshooting

```bash
kubectl get nodes

kubectl describe node <node-name>

kubectl get events -A
```

## Issue 4: Karpenter Is Deleting Nodes Unexpectedly

### Possible Reasons

- Consolidation configuration.
- Node expiration.
- Drift.
- Spot interruption.
- Manual node deletion.

### Troubleshooting

```bash
kubectl describe nodepool default

kubectl get nodeclaims

kubectl get events -A

kubectl logs -n kube-system deployment/karpenter
```

Also inspect NodePool disruption budgets and Pod Disruption Budgets.

## Issue 5: Karpenter Is Not Deleting Empty Nodes

### Check

- Is consolidation enabled?
- Has consolidateAfter elapsed?
- Are disruption budgets restricting deletion?
- Are there scheduling constraints?
- Is the node protected from disruption?

Consolidation is not guaranteed immediately.

---

# 19. Production Best Practices

As a DevOps Engineer, remember these points.

| Best Practice | Why? |
|---|---|
| Set CPU and memory requests | Helps Karpenter select suitable nodes |
| Use multiple Availability Zones | Improves availability |
| Configure NodePool limits | Prevents uncontrolled infrastructure growth |
| Use Pod Disruption Budgets | Protects application availability |
| Configure disruption budgets | Controls node replacement |
| Monitor Karpenter logs | Helps identify provisioning issues |
| Use Spot carefully | Handles infrastructure interruptions |
| Enable consolidation carefully | Reduces infrastructure costs |
| Keep controller capacity available | Helps maintain provisioning |
| Review EC2 quotas | Avoids capacity provisioning failures |

### Additional Production Considerations

1. Keep critical system workloads on reliable capacity.
2. Use multiple application replicas.
3. Configure readiness and liveness probes.
4. Use appropriate resource requests and limits.
5. Configure interruption handling for Spot instances.
6. Review node expiration policies.
7. Monitor EC2 costs.
8. Test node replacement in a non-production environment.
9. Review Pod Disruption Budgets.
10. Keep Karpenter and its AWS provider version compatible.

---

# 20. Monitoring and Logging

Monitoring is important for production Karpenter environments.

### Kubernetes Monitoring

```bash
kubectl get nodes

kubectl get nodeclaims

kubectl get pods -n kube-system

kubectl top nodes

kubectl top pods -A
```

### Karpenter Controller Logs

```bash
kubectl logs -n kube-system deployment/karpenter
```

### Important Monitoring Areas

| Metric / Area | Purpose |
|---|---|
| Node count | Monitor worker node growth |
| Pending Pods | Identify scheduling problems |
| NodeClaims | Monitor node provisioning |
| CPU utilization | Monitor compute usage |
| Memory utilization | Monitor memory usage |
| Provisioning errors | Identify AWS or scheduling failures |
| Consolidation activity | Monitor cost optimization |
| Spot interruptions | Monitor capacity disruptions |
| EC2 costs | Monitor infrastructure expenses |

Prometheus and Grafana can be used to monitor Kubernetes and Karpenter metrics.

CloudWatch can also help monitor AWS infrastructure.

---

# 21. Real-Time Production Scenarios

## Scenario 1: Application Traffic Increases

1. Application traffic increases.
2. HPA increases Pod replicas.
3. Existing worker nodes don't have enough capacity.
4. New Pods remain Pending.
5. Karpenter detects unschedulable Pods.
6. Karpenter launches additional EC2 instances.
7. Kubernetes schedules new Pods.

## Scenario 2: Application Traffic Decreases

1. Traffic decreases.
2. HPA reduces Pod replicas.
3. Worker nodes become underutilized.
4. Karpenter evaluates consolidation.
5. Workloads are moved if needed and safe.
6. Unnecessary nodes are removed.

## Scenario 3: Spot Instance Interruption

1. AWS sends a Spot interruption warning.
2. Karpenter detects the interruption when interruption handling is configured.
3. Karpenter initiates appropriate node disruption handling.
4. Workloads are drained where possible.
5. Replacement capacity can be provisioned.
6. Kubernetes schedules workloads on available nodes.

## Scenario 4: Production Application Requires More CPU

1. New application replicas are created.
2. Pods request 2 CPU each.
3. Existing nodes do not have enough allocatable CPU.
4. Pods remain unschedulable.
5. Karpenter checks NodePool requirements.
6. Karpenter selects a suitable EC2 instance.
7. New worker node joins EKS.
8. Pending Pods become Running.

## Scenario 5: EC2 Instance Launch Fails

1. Karpenter creates a NodeClaim.
2. AWS rejects the launch request.
3. Controller logs show the provisioning error.
4. DevOps engineer checks IAM permissions.
5. DevOps engineer checks EC2 quotas and instance availability.
6. The configuration or capacity issue is fixed.
7. Karpenter retries provisioning when appropriate.

---

# 22. Karpenter Interview Questions and Answers

## Beginner-Level Questions

### Q1. What is Karpenter?

Karpenter is an open-source Kubernetes Node Autoscaler. It automatically provisions and manages worker nodes based on Pod scheduling requirements.

### Q2. Why do we use Karpenter?

We use Karpenter to automate worker node management, improve resource utilization and optimize infrastructure costs.

### Q3. What is the main purpose of Karpenter in AWS?

Its main purpose is to automatically provision EC2 worker nodes for Kubernetes workloads running on Amazon EKS.

### Q4. What is a NodePool?

NodePool defines the rules and requirements for nodes that Karpenter can provision.

### Q5. What is EC2NodeClass?

EC2NodeClass defines AWS-specific configurations such as AMI, IAM role, subnet and security groups.

### Q6. What is NodeClaim?

NodeClaim represents a request to provision a new Kubernetes worker node.

### Q7. Does Karpenter scale Pods?

No. Karpenter provisions worker nodes. HPA or other workload autoscalers manage Pod replicas.

### Q8. When does Karpenter create a new node?

When Kubernetes identifies unschedulable Pods and Karpenter finds a suitable node configuration to accommodate them.

### Q9. Does Karpenter work only with AWS?

No. Karpenter has a provider-based architecture. The AWS provider supports EC2 provisioning for EKS.

### Q10. Can Karpenter use Spot Instances?

Yes. Karpenter supports both Spot and On-Demand EC2 capacity.

## Intermediate-Level Questions

### Q11. Explain Karpenter architecture.

Karpenter has a controller that watches for unschedulable Pods. It uses NodePool and EC2NodeClass configurations to identify suitable infrastructure. It creates a NodeClaim, launches an EC2 instance and registers the instance as a Kubernetes worker node.

### Q12. What is consolidation?

Consolidation is a cost-optimization feature that removes or replaces unnecessary and underutilized nodes when workloads can safely run on fewer or cheaper nodes.

### Q13. What is the difference between Karpenter and Cluster Autoscaler?

Cluster Autoscaler scales existing node groups. Karpenter directly provisions suitable nodes based on Pod requirements without requiring predefined node groups.

### Q14. What happens when a Pod requests more CPU than existing nodes can provide?

The Pod remains unschedulable. Karpenter detects it, checks NodePool requirements and attempts to provision a suitable EC2 instance.

### Q15. Does Karpenter use CPU utilization to create new nodes?

Not directly. It primarily responds to unschedulable Pods and their resource requests. High CPU usage alone does not trigger node provisioning.

### Q16. What is Node Expiration?

Node expiration allows Karpenter to replace nodes after a configured lifetime.

Example:

```yaml
expireAfter: 720h
```

This represents 30 days.

### Q17. What is Drift in Karpenter?

Drift happens when an existing node no longer matches the desired NodePool or EC2NodeClass configuration. Karpenter can replace the affected node.

### Q18. How does Karpenter handle Spot interruptions?

When interruption handling is configured, Karpenter detects upcoming interruption events, coordinates Pod draining and attempts to provision replacement capacity.

### Q19. Can we have multiple NodePools?

Yes. We can create different NodePools for production, development, GPU workloads, Spot instances and other workload requirements.

### Q20. What is Bin Packing?

Bin packing means placing Pods efficiently on fewer worker nodes to reduce unused resources and infrastructure costs.

## Advanced and Production-Level Questions

### Q21. How do you troubleshoot if Karpenter is not provisioning nodes?

I would:

1. Check Pending Pods.
2. Check Karpenter controller logs.
3. Check NodePool status.
4. Check EC2NodeClass status.
5. Check NodeClaims.
6. Verify IAM permissions.
7. Verify subnet and security group discovery tags.
8. Check EC2 quotas and available capacity.

### Q22. What happens if the Karpenter Controller goes down?

Karpenter cannot process new provisioning and disruption decisions while the controller is unavailable.

Existing worker nodes and running workloads generally continue operating.

I would check controller Pod status, logs, IAM permissions and resource availability.

### Q23. How do you protect critical applications from node disruption?

I would use:

- Pod Disruption Budgets.
- Multiple application replicas.
- Readiness probes.
- Topology spread constraints.
- NodePool disruption budgets.
- The `karpenter.sh/do-not-disrupt` annotation where appropriate.

### Q24. How do you reduce AWS infrastructure costs using Karpenter?

I would:

1. Enable consolidation.
2. Use Spot instances for fault-tolerant workloads.
3. Configure suitable instance families.
4. Set NodePool resource limits.
5. Configure accurate CPU and memory requests.
6. Monitor EC2 utilization and costs.

### Q25. Can Karpenter replace an expensive EC2 instance with a cheaper instance?

Yes. Consolidation can replace an existing node with a cheaper suitable instance if the workloads can be rescheduled and scheduling and disruption constraints are satisfied.

### Q26. What is the difference between HPA and Karpenter?

HPA increases or decreases Pod replicas. Karpenter provisions or removes worker nodes based on Kubernetes scheduling requirements.

### Q27. What happens if no EC2 instance satisfies Pod requirements?

Karpenter cannot provision a suitable node. The Pod remains unschedulable until the requirements, available capacity or infrastructure constraints change.

### Q28. How do you configure Karpenter for production?

I would configure:

- Highly available controller capacity.
- Proper IAM permissions.
- Multiple Availability Zones.
- Appropriate NodePools.
- EC2NodeClass configurations.
- NodePool resource limits.
- Disruption budgets.
- Spot interruption handling.
- Monitoring and alerts.
- Accurate Pod resource requests and limits.

### Q29. What is the difference between NodePool and Kubernetes Node?

NodePool is a Karpenter custom resource that defines provisioning rules. Node is an actual worker machine registered in the Kubernetes cluster.

### Q30. Can Karpenter work with existing EKS Managed Node Groups?

Yes. Karpenter can work alongside existing Managed Node Groups.

For example, we can keep system components on a managed node group and provision application workloads using Karpenter.

---

# 23. Quick Revision Notes

| Question | Answer |
|---|---|
| What is Karpenter? | Kubernetes Node Autoscaler |
| What does it create? | EC2 worker nodes |
| Main component? | Controller |
| NodePool? | Provisioning rules |
| EC2NodeClass? | AWS infrastructure settings |
| NodeClaim? | Node provisioning request |
| Scale Out? | Add worker nodes |
| Scale In? | Remove unnecessary nodes |
| Consolidation? | Optimize node count and cost |
| Drift? | Configuration mismatch |
| Expiration? | Node lifetime |
| Spot? | Discounted, interruptible EC2 capacity |
| HPA? | Pod autoscaling |
| Cluster Autoscaler? | Node-group autoscaling |
| Does high CPU alone trigger Karpenter? | No |

---

# 24. Learning Roadmap

Follow this learning order:

1. Understand Karpenter architecture.
2. Understand Controller, NodePool, EC2NodeClass and NodeClaim.
3. Understand Karpenter vs Cluster Autoscaler.
4. Understand HPA + Karpenter integration.
5. Install Karpenter on AWS EKS.
6. Create NodePool and EC2NodeClass.
7. Deploy an application.
8. Trigger node provisioning.
9. Test consolidation.
10. Test node expiration.
11. Test Spot interruption handling.
12. Practise production troubleshooting.
13. Prepare interview questions.

---

# 25. Official Documentation

1. Karpenter Official Documentation:
   https://karpenter.sh/docs/

2. Karpenter Concepts:
   https://karpenter.sh/docs/concepts/

3. NodePool:
   https://karpenter.sh/docs/concepts/nodepools/

4. EC2NodeClass:
   https://karpenter.sh/docs/concepts/nodeclasses/

5. Disruption and Consolidation:
   https://karpenter.sh/docs/concepts/disruption/

6. Karpenter Installation:
   https://karpenter.sh/docs/getting-started/getting-started-with-karpenter/

7. AWS EKS Best Practices:
   https://docs.aws.amazon.com/eks/latest/best-practices/karpenter.html

8. Karpenter AWS GitHub Repository:
   https://github.com/aws/karpenter-provider-aws

---

# Final Interview Preparation Tips

Before attending a DevOps interview, make sure you can explain:

1. What is Karpenter?
2. Why do we need Karpenter?
3. Explain Karpenter architecture.
4. What is NodePool?
5. What is EC2NodeClass?
6. What is NodeClaim?
7. How does Karpenter create EC2 instances?
8. What is consolidation?
9. What is the difference between Karpenter and Cluster Autoscaler?
10. How does HPA work with Karpenter?
11. How do you troubleshoot Pending Pods?
12. How do you reduce EC2 costs using Karpenter?

**Important:** Don't just memorize the answers. Practise explaining the architecture and troubleshooting a Pending Pod scenario using your own words.

**End of Karpenter Notes.**
