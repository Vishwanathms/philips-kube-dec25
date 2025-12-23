# Detailed Step-by-Step: Enable ALB (AWS Load Balancer Controller) on an EKS Cluster

> This guide assumes:
> - You have AWS CLI configured (`aws sts get-caller-identity` works)
> - You have kubectl access to the EKS cluster (`kubectl get nodes` works)
> - You have Helm installed locally

## 0) Collect required inputs
Set these values (replace with your real values):

- CLUSTER_NAME: `my-eks-cluster`
- REGION: `us-west-2`
- NAMESPACE for Ingress apps: `u15`

Optionally export in your shell:
```bash
export CLUSTER_NAME=my-eks-cluster
export REGION=us-west-2
export APP_NS=u15
```

## 1) Confirm Kubernetes access
```bash
kubectl get nodes
kubectl get ns | head
```

## 2) Confirm or create the IngressClass `alb`
Check:
```bash
kubectl get ingressclass
```

If `alb` is missing, apply:
```bash
kubectl apply -f manifests/ingressclass-alb.yaml
```

## 3) Create the IRSA role + ServiceAccount (manual method; no eksctl required)

### 3.1 Get Account ID and OIDC issuer
```bash
aws sts get-caller-identity --query Account --output text
aws eks describe-cluster --name $CLUSTER_NAME --region $REGION   --query "cluster.identity.oidc.issuer" --output text
```

- If the OIDC issuer is empty, enable OIDC for your cluster (preferred via eksctl/console).
  (In most modern clusters it is present.)

### 3.2 Create IAM policy for the controller
AWS provides a recommended policy JSON in their docs; in a lab you may use a broad policy,
but in production use the official least-privilege policy.

Create policy (example; adjust as per your org policy):
```bash
aws iam create-policy   --policy-name AWSLoadBalancerControllerIAMPolicy   --policy-document file://alb-controller-policy.json
```

Capture the policy ARN:
```bash
aws iam list-policies --scope Local --query "Policies[?PolicyName=='AWSLoadBalancerControllerIAMPolicy'].Arn" --output text
```

### 3.3 Create IAM role trust policy for the ServiceAccount
Create a trust policy that allows the ServiceAccount:
`system:serviceaccount:kube-system:aws-load-balancer-controller`
to assume the role via OIDC.

(See `TROUBLESHOOTING_PLAYBOOK.md` for a trust-policy template.)

Create the role:
```bash
aws iam create-role   --role-name AmazonEKSLoadBalancerControllerRole   --assume-role-policy-document file://trust-policy.json
```

Attach the controller policy:
```bash
aws iam attach-role-policy   --role-name AmazonEKSLoadBalancerControllerRole   --policy-arn <YOUR_POLICY_ARN>
```

### 3.4 Create the Kubernetes ServiceAccount and annotate it with role ARN
```bash
kubectl create sa aws-load-balancer-controller -n kube-system
kubectl annotate sa aws-load-balancer-controller -n kube-system   eks.amazonaws.com/role-arn=arn:aws:iam::<ACCOUNT_ID>:role/AmazonEKSLoadBalancerControllerRole
```

Verify annotation:
```bash
kubectl describe sa aws-load-balancer-controller -n kube-system | sed -n '1,120p'
```

## 4) Install AWS Load Balancer Controller via Helm

Add repo:
```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo update
```

Install (reusing the precreated ServiceAccount):
```bash
helm install aws-load-balancer-controller eks/aws-load-balancer-controller   -n kube-system   --set clusterName=$CLUSTER_NAME   --set serviceAccount.create=false   --set serviceAccount.name=aws-load-balancer-controller   --set region=$REGION   --set v=2
```

If you see: `cannot re-use a name that is still in use`
Use upgrade instead:
```bash
helm upgrade aws-load-balancer-controller eks/aws-load-balancer-controller   -n kube-system   --set clusterName=$CLUSTER_NAME   --set serviceAccount.create=false   --set serviceAccount.name=aws-load-balancer-controller   --set region=$REGION   --set v=2
```

## 5) Verify controller is running
```bash
kubectl get pods -n kube-system -l app.kubernetes.io/name=aws-load-balancer-controller
kubectl logs -n kube-system deploy/aws-load-balancer-controller --tail=50
```

Healthy logs typically show controllers starting (ingress/service/targetGroupBinding).

## 6) IMPORTANT: If IMDS is blocked, pass VPC ID explicitly (common enterprise issue)
If logs contain:
- `failed to fetch VPC ID from instance metadata (ec2imds)... context deadline exceeded`

Then get VPC ID:
```bash
aws eks describe-cluster --name $CLUSTER_NAME --region $REGION   --query "cluster.resourcesVpcConfig.vpcId" --output text
```

And upgrade with vpcId:
```bash
helm upgrade aws-load-balancer-controller eks/aws-load-balancer-controller   -n kube-system   --set clusterName=$CLUSTER_NAME   --set serviceAccount.create=false   --set serviceAccount.name=aws-load-balancer-controller   --set region=$REGION   --set vpcId=<vpc-...>   --set v=2
```

## 7) Deploy sample apps and Ingress
Create namespace:
```bash
kubectl create ns $APP_NS || true
```

Apply sample apps:
```bash
kubectl apply -n $APP_NS -f manifests/apps/py1.yaml
kubectl apply -n $APP_NS -f manifests/apps/py2.yaml
kubectl apply -n $APP_NS -f manifests/apps/py1-canary.yaml
```

Apply basic ingress (path routing):
```bash
kubectl apply -f manifests/ingress-basic-path.yaml
```

Or apply canary ingress:
```bash
kubectl apply -f manifests/ingress-canary-weighted.yaml
```

## 8) Confirm ALB provisioned
```bash
kubectl get ingress -n $APP_NS
kubectl describe ingress -n $APP_NS python-alb-ingress
```

Expected:
- `CLASS` = `alb`
- `ADDRESS` populated with `*.elb.amazonaws.com`

Test:
```bash
ALB_DNS=$(kubectl get ingress -n $APP_NS python-alb-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -s "http://$ALB_DNS/py1"
curl -s "http://$ALB_DNS/py2"
```
