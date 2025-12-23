
Create policy:
```
aws iam create-policy \
  --policy-name AWSLoadBalancerControllerIAMPolicy \
  --policy-document file://alb-controller-policy.json
```
STEP 3️⃣ Create IAM Role (IRSA role)
3.1 Get OIDC provider ID
```
aws eks describe-cluster \
  --name <CLUSTER_NAME> \
  --region <REGION> \
  --query "cluster.identity.oidc.issuer" \
  --output text
```

==================
3.3 Create IAM Role
```
aws iam create-role \
  --role-name AmazonEKSLoadBalancerControllerRole \
  --assume-role-policy-document file://trust-policy.json
```

Attach policy:

```
aws iam attach-role-policy \
  --role-name AmazonEKSLoadBalancerControllerRole \
  --policy-arn arn:aws:iam::443370714870:policy/AWSLoadBalancerControllerIAMPolicy
```

=================
STEP 4️⃣ Create Kubernetes ServiceAccount (annotated)
kubectl create sa aws-load-balancer-controller -n kube-system


Annotate it:

kubectl annotate sa aws-load-balancer-controller \
  -n kube-system \
  eks.amazonaws.com/role-arn=arn:aws:iam::443370714870:role/AmazonEKSLoadBalancerControllerRole


Verify:

kubectl describe sa aws-load-balancer-controller -n kube-system