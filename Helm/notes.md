## Helm

- helm is a Package manager for k8s
- m helps k8s to deploy and manage the apps.
- suppose you have to deploy the microservice apps in k8s : 
    - you need the Deployment, Service, ConfigMap, Secret, Ingress and lot more k8s object to manage the cluster
- without help you need to maintain seperate yml file for each all of these resource
- imagine you have 20 microservices so managing the multiple yml file becomes difficult.
- Helm solve this problem using the reusable charts.

## Helm Architecture

![](./notes.assets/notes-1797761845934-1.png)

- lets understand this architecture
- helm mainly contain these concepts :
    - Helm CLI : Command line Interface
    - Chart: package containing k8s templates
    - Values.yaml: Default COnfigurations
    - templates: Dynamic k8s menifeast
    - Release : Installed instance of chart
    - Repository: Location to store and distrubute chart
    - k8s API Server: Create and k8s resources

## How Helm works?
- suppose you execute: 
```bash
    helm install my-app ./my-chart
```
the process: 
    1. Helm read CHart.yml
    2. Helm load the values.yaml
    3. Helm Process templates
    4. helm generate the k8s yaml manifeast
    5. Helm connect with k8s api server 
    6. k8s create the requested resources 
    7 Helm store the release info in the cluster

## Helm Imp Terminology

- Chart: Package containing k8s resources.
- Release: An Installed instance of chart
- Repository: place where charts are stored.
- values: Configurations to supplied to templates.
- Template: dymanic k8s YML files 
- Revision: Version number of release deployment history
- Rollback: return to a previous release version
- Dependency: Another chart require by chart
- Hook: Action triggred at a specific Helm lifecycle event.

## What is chart?

Chart is a collection of files used to deploy an apps in k8s.
``` bash nginx-chart/
Ex: 
├── Chart.yaml
├── values.yaml
└── templates/
    ├── deployment.yaml
    └── service.yaml
```

## What is release? 
Suppose you installed same ininx chart twice
```bash
helm install frontend ./nginx-chart
helm install backend ./nginx-chart
```
Here: 
    - Chart: nginx-chart
    - first release: frontend
    - second release: backend
One chartcan have multiple release

## Lets create our first Helm chart

```bash
helm create my-app
```
This cmd create achart structure
![](./notes.assets/notes-1797763273692-1.png)

1. Chart.yaml: 
```bash
apiVersion: v2 # chart format version

name: myapp # chart name

description: My first Helm application  # chart description

type: application  # application or libary

version: 0.1.0  # Version of the Helm chart

appVersion: "1.0.0"  # Version of the app being deployed
```
2. values.yaml: This file contain default configurations

```bash
Ex:
-------------------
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

3. templates/: this directory contain k8s menifeast templates
For Example :
```bash
templates/
├── deployment.yaml
├── service.yaml
└── ingress.yaml
```
Helm read these files and replaces template expression with actual values.


4. _helpers.tpl : this file contain resusable template definations.
For example, we can define a common application name once and reuse it in multiple templates.
```bash
{{- define "myapp.name" -}}
{{- .Chart.Name | trunc 63 | trimSuffix "-" }}
{{- end }}
```

Use it in Deployment:
```bash
metadata:
  name: {{ include "myapp.name" . }}
```
This avoid the repeating the same logic in multiple files

5. charts/ : this directory stores dependent charts 

For Exmaple : 
youe app may require:
    - redish
    - postgress SQL
    - Rabbit MQ

6. .helmignore : WOrks similler to .gitignore 
    It excludes a unnecessary files when packaging a chart.

## Helm Templates

This is where Helm becomes powerful
Suppose your k8s deployment need 3 replica 

Normally: 
```bash
spec:
  replicas: 3
```

But what if Dev needs 1 replica and Production needs 5?
We use Helm template variables

Example: Deployment template
File: templates/deployment.yaml

```bash
apiVersion: apps/v1
kind: Deployment

metadata:
  name: {{ .Release.Name }}

spec:
  replicas: {{ .Values.replicaCount }}

  selector:
    matchLabels:
      app: {{ .Release.Name }}

  template:
    metadata:
      labels:
        app: {{ .Release.Name }}

    spec:
      containers:
        - name: nginx
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"

          ports:
            - containerPort: 80

          resources:
            requests:
              cpu: {{ .Values.resources.requests.cpu | quote }}
              memory: {{ .Values.resources.requests.memory | quote }}

            limits:
              cpu: {{ .Values.resources.limits.cpu | quote }}
              memory: {{ .Values.resources.limits.memory | quote }}
```

![](./notes.assets/notes-1797764501743-1.png)

Example 1: Values replacement

| Vakues.yaml | Template | Generated Kubernetes YAML: |
|-------------|----------|----------------------------|
| ```bash replicaCount: 3 ``` | ```bash replicas: {{ .Values.replicaCount }}``` | ```bash replicas: 3```

Helm converts the template into normal Kubernetes YAML before submitting it to the API Server.

Example 2: Default function

```bash replicas: {{ .Values.replicaCount | default 2 }}```

if replicaCount is not provided , Helm uses 2.
Note: default also also treats zero, false and empty values as empty. if a zero is valid intended value, use an explict presence check instad

Example 3: If condition

if you want to enable ingress only in production.
values.yaml
```bash ingress:
  enabled: true
```
Template:
```bash
{{- if .Values.ingress.enabled }}

apiVersion: networking.k8s.io/v1
kind: Ingress

metadata:
  name: myapp-ingress

spec:
  rules:
    - host: myapp.example.com

{{- end }}
```
if enabled: false then helm will not generate the ingress resource.

Example 4: Range
suppose your app requires multiple container ports.
| values.yaml | Template | Generated output |
|-------------|----------|------------------|
| `ports: [8080, 9090, 7070]` | `range .Values.ports` | `containerPort: 8080, 9090, 7070` |

Example 5: With condition
You can change the current template context using with

``bash
{{- with .Values.resources }}
resources:
  requests:
    cpu: {{ .requests.cpu | quote }}
    memory: {{ .requests.memory | quote }}
{{- end }}
``` 

Inside with, the dot (.) refers to .Values.resources, not the original root context.

Use $ to access the root context.

## Helm Values – Environment Management
This is one of the production example

We dont want to maintain diffrent charts for Dev, QA and Prod
Instead we maintain one chart with diffrent values files.

Project structure

```bash
myapp/
│
├── Chart.yaml
├── values.yaml
│
├── values-dev.yaml
├── values-qa.yaml
├── values-prod.yaml
│
└── templates/
    ├── deployment.yaml
    └── service.yaml
```

Default values.yaml
```bash
replicaCount: 1

image:
  repository: nginx
  tag: "1.27"

service:
  port: 80
```


values-dev.yaml
```bash
replicaCount: 1

image:
  tag: "dev-10"
```

values-qa.yaml

```bash
replicaCount: 2

image:
  tag: "qa-20"
```

values-prod.yaml
```bash
replicaCount: 5

image:
  tag: "v1.0.0"
```

Deploy in different environments

Development: ```bash
helm upgrade --install myapp ./myapp \
  -f values-dev.yaml \
  -n dev --create-namespace
```

QA: 
```bash
helm upgrade --install myapp ./myapp \
  -f values-dev.yaml \
  -n dev --create-namespace
```

Prod: 
```bash
helm upgrade --install myapp ./myapp \
  -f values-prod.yaml \
  -n production --create-namespace
```

Multiple values files – Which one has priority?

| File / Command | replicaCount | Priority |
|----------------|--------------|----------|
| values.yaml | 1 | Lower |
| values-prod.yaml | 5 | Higher |
| Final output | 5 | Applied value |

## Rule: The last supplied values file wins when the same key is defined more than once.
 
 You can also override values through the command line:
 ```bash
helm upgrade --install myapp ./myapp \
  -f values-prod.yaml \
  --set replicaCount=10
 ```

 ### Production recommendation

 Keep: 
    - One common chart
    - Seperate env values files
    - diffrent image tags for environments
    - env specific resource request and limit.
    - production configuartion under version control.
     