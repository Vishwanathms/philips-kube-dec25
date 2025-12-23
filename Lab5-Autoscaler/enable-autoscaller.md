
## What Cluster Autoscaler Does (Quick Recap)

* **Scales out** node groups when pods are pending due to insufficient CPU/memory
* **Scales in** nodes when they are under-utilized
* Works with **Managed Node Groups** and **Self-managed ASGs**
* Uses **Auto Scaling Groups (ASG)** under the hood

![Image](https://docs.aws.amazon.com/images/eks/latest/best-practices/images/autoscaling/cas_architecture.png?utm_source=chatgpt.com)

![Image](https://cdn.shortpixel.ai/spai/q_lossless%2Bret_img%2Bto_webp/www.apptio.com/wp-content/uploads/ca-process-1.png?utm_source=chatgpt.com)

![Image](https://kodekloud.com/kk-media/image/upload/v1752862754/notes-assets/images/AWS-EKS-EKS-Node-Groups/node-group-api-server-architecture.jpg?utm_source=chatgpt.com)

---

## Prerequisites (EKS)

✔ EKS cluster running
✔ Managed Node Group or ASG
✔ kubectl & aws cli configured
✔ Metrics Server installed (recommended)

```bash
kubectl get deployment metrics-server -n kube-system
```

---

## Step 1: Tag Your Node Group / ASG (MANDATORY)

Cluster Autoscaler discovers node groups **only via tags**.

### Required Tags

```text
k8s.io/cluster-autoscaler/enabled = true
k8s.io/cluster-autoscaler/<cluster-name> = owned
```

### Example (AWS CLI)

```bash
aws autoscaling create-or-update-tags \
  --tags \
  ResourceId=eks-ng-123456,ResourceType=auto-scaling-group,Key=k8s.io/cluster-autoscaler/enabled,Value=true,PropagateAtLaunch=true \
  ResourceId=eks-ng-123456,ResourceType=auto-scaling-group,Key=k8s.io/cluster-autoscaler/my-eks-cluster,Value=owned,PropagateAtLaunch=true
```

📌 **Common Lab Mistake**: Autoscaler pod runs but never scales → tags missing

---

## Step 2: Create IAM Policy for Cluster Autoscaler

### IAM Policy (Minimum Required)

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "autoscaling:DescribeAutoScalingGroups",
        "autoscaling:DescribeAutoScalingInstances",
        "autoscaling:DescribeLaunchConfigurations",
        "autoscaling:DescribeTags",
        "autoscaling:SetDesiredCapacity",
        "autoscaling:TerminateInstanceInAutoScalingGroup",
        "ec2:DescribeLaunchTemplateVersions"
      ],
      "Resource": "*"
    }
  ]
}
```

---

## Step 3 (BEST PRACTICE): Use IRSA (IAM Role for Service Account)

### Create IAM Role with Trust Policy

Trust the EKS OIDC provider.

### Attach Policy to Role

Attach the policy created above.

---

## Step 4: Create ServiceAccount (IRSA)

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: cluster-autoscaler
  namespace: kube-system
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::<ACCOUNT_ID>:role/EKSClusterAutoscalerRole
```

```bash
kubectl apply -f service-account.yaml
```

---

## Step 5: Deploy Cluster Autoscaler

### Official Deployment (Recommended Version)

⚠ Always match **Kubernetes version**

Example for **K8s 1.29+**

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cluster-autoscaler
  namespace: kube-system
spec:
  replicas: 1
  selector:
    matchLabels:
      app: cluster-autoscaler
  template:
    metadata:
      labels:
        app: cluster-autoscaler
      annotations:
        prometheus.io/scrape: "true"
        prometheus.io/port: "8085"
    spec:
      serviceAccountName: cluster-autoscaler
      containers:
      - image: registry.k8s.io/autoscaling/cluster-autoscaler:v1.29.0
        name: cluster-autoscaler
        command:
        - ./cluster-autoscaler
        - --cloud-provider=aws
        - --cluster-name=my-eks-cluster
        - --balance-similar-node-groups
        - --skip-nodes-with-system-pods=false
        - --skip-nodes-with-local-storage=false
        resources:
          limits:
            cpu: 100m
            memory: 600Mi
          requests:
            cpu: 100m
            memory: 600Mi
```

```bash
kubectl apply -f cluster-autoscaler.yaml
```

---

## Step 6: Verify Installation

### Check Pod

```bash
kubectl get pods -n kube-system | grep cluster-autoscaler
```

### Check Logs (MOST IMPORTANT)

```bash
kubectl logs -n kube-system deploy/cluster-autoscaler
```

Look for:

```text
Scale-up: setting group eks-ng-1 size to 2
```

---

## Step 7: Test Autoscaling (Lab-Friendly)

### Create High Resource Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cpu-hog
spec:
  containers:
  - name: stress
    image: busybox
    command: ["sh","-c","while true; do :; done"]
    resources:
      requests:
        cpu: "2000m"
```

```bash
kubectl apply -f cpu-hog.yaml
```

### Expected Behavior

```bash
kubectl get pods
kubectl get nodes
```

✔ Pod → Pending
✔ New node → Added
✔ Pod → Running

---

## Common Issues (Real-World + Lab)

| Problem                      | Root Cause                |
| ---------------------------- | ------------------------- |
| Autoscaler running, no scale | ASG tags missing          |
| AccessDenied errors          | IAM role/policy issue     |
| Pod Pending forever          | NodeGroup maxSize reached |
| Works locally, not EKS       | IRSA not configured       |

