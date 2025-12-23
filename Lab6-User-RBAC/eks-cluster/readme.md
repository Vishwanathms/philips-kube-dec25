Below is the **manual (no-Terraform)**, **step-by-step** way to do exactly what your Terraform does:

* Create an **IAM user**
* Attach **minimal EKS permissions** (`DescribeCluster`, `ListClusters`)
* Create a **namespace**
* Create a **Role** (pods read-only + logs)
* Create a **RoleBinding** (bind Kubernetes “User” to the Role)
* Update **aws-auth ConfigMap** to map IAM user → Kubernetes username

> Assumptions (match your TF):
>
> * Auth mode includes ConfigMap (legacy `aws-auth`) mapping.
> * Your IAM username you want in Kubernetes is the same (example: `user15`).
> * Namespace example: `u15`
> * Region example: `us-west-2`
> * Cluster example: `my-eks-cluster`

---

## 0) Set variables (recommended)

```bash
export AWS_REGION="us-west-2"
export CLUSTER_NAME="my-eks-cluster"
export USER_NAME="user15"
export NAMESPACE="u15"
export POLICY_NAME="${USER_NAME}-eks-describe"
```

---

## 1) Create the IAM user

```bash
aws iam create-user \
  --user-name "$USER_NAME" \
  --path "/eks-users/"
```

Optional tags (similar to TF):

```bash
aws iam tag-user \
  --user-name "$USER_NAME" \
  --tags Key=Name,Value="$USER_NAME" Key=Purpose,Value="EKS Pod Read-Only Access" Key=ManagedBy,Value="Manual" Key=Environment,Value="Lab"
```

---

## 2) Create access keys for the user

```bash
aws iam create-access-key --user-name "$USER_NAME"
```

> Save the `AccessKeyId` and `SecretAccessKey` output securely.

---

## 3) Create the minimal IAM policy (Describe/List EKS)

Create a policy JSON file:

```bash
cat > eks-describe-policy.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "eks:DescribeCluster",
        "eks:ListClusters"
      ],
      "Resource": "*"
    }
  ]
}
EOF
```

Create the policy in IAM:

```bash
aws iam create-policy \
  --policy-name "$POLICY_NAME" \
  --policy-document file://eks-describe-policy.json
```

Capture the policy ARN:

```bash
export POLICY_ARN=$(aws iam list-policies --scope Local --query "Policies[?PolicyName=='$POLICY_NAME'].Arn | [0]" --output text)
echo "$POLICY_ARN"
```

Attach the policy to the user:

```bash
aws iam attach-user-policy \
  --user-name "$USER_NAME" \
  --policy-arn "$POLICY_ARN"
```

---

## 4) Ensure your admin kubectl is connected to the EKS cluster

Run this as the **cluster admin** (not the new user):

```bash
aws eks update-kubeconfig \
  --region "$AWS_REGION" \
  --name "$CLUSTER_NAME"
```

Verify:

```bash
kubectl get nodes
```

---

## 5) Create the namespace

```bash
kubectl create namespace "$NAMESPACE"
```

(Optional labels like TF)

```bash
kubectl label namespace "$NAMESPACE" name="$NAMESPACE" purpose="user-workspace" --overwrite
```

---

## 6) Create the Kubernetes Role (pod read-only + logs)

```bash
cat > pod-readonly-role.yaml <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-readonly
  namespace: ${NAMESPACE}
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get","list","watch"]
- apiGroups: [""]
  resources: ["pods/log"]
  verbs: ["get","list"]
EOF

kubectl apply -f pod-readonly-role.yaml
```

---

## 7) Create RoleBinding (bind Kubernetes “User” to Role)

⚠️ Important: The `subject.name` must match the **Kubernetes username** that EKS will see after `aws-auth` mapping. In your TF, this is `var.user_name`.

```bash
cat > pod-readonly-binding.yaml <<EOF
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: pod-readonly-binding
  namespace: ${NAMESPACE}
subjects:
- kind: User
  name: ${USER_NAME}
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: pod-readonly
  apiGroup: rbac.authorization.k8s.io
EOF

kubectl apply -f pod-readonly-binding.yaml
```

---

## 8) Map the IAM user in `aws-auth` ConfigMap

Get the IAM user ARN:

```bash
export USER_ARN=$(aws iam get-user --user-name "$USER_NAME" --query 'User.Arn' --output text)
echo "$USER_ARN"
```

Now edit aws-auth:

```bash
kubectl -n kube-system edit configmap aws-auth
```

Inside `data:` → `mapUsers: |` add an entry like this (keep indentation exactly):

```yaml
mapUsers: |
  - userarn: arn:aws:iam::<ACCOUNT_ID>:user/eks-users/user15
    username: user15
    groups: []
```

> If `mapUsers: |` already has entries, **append** yours under it.

Save and exit.

Verify aws-auth now includes your mapping:

```bash
kubectl -n kube-system get configmap aws-auth -o yaml | sed -n '/mapUsers:/,$p'
```

---

## 9) Configure AWS CLI for the new IAM user (on student machine)

```bash
aws configure --profile "$USER_NAME"
# Enter Access Key / Secret Key / region / output format
```

Test identity:

```bash
aws sts get-caller-identity --profile "$USER_NAME"
```

---

## 10) Create a kubeconfig for the new user and test access

Generate kubeconfig that uses AWS IAM authentication:

```bash
aws eks update-kubeconfig \
  --region "$AWS_REGION" \
  --name "$CLUSTER_NAME" \
  --profile "$USER_NAME" \
  --alias "${CLUSTER_NAME}-${USER_NAME}"
```

Test pod list in allowed namespace:

```bash
kubectl --context "${CLUSTER_NAME}-${USER_NAME}" -n "$NAMESPACE" get pods
```

Try an action that should FAIL (create pod):

```bash
kubectl --context "${CLUSTER_NAME}-${USER_NAME}" -n "$NAMESPACE" run test --image=nginx
```

Try reading logs (should work if pod exists):

```bash
kubectl --context "${CLUSTER_NAME}-${USER_NAME}" -n "$NAMESPACE" logs <pod-name>
```

Try accessing other namespace (should FAIL):

```bash
kubectl --context "${CLUSTER_NAME}-${USER_NAME}" -n kube-system get pods
```

---

## One-line kubectl using kubeconfig file (what you asked earlier)

If you saved kubeconfig to a file (example `user15-kubeconfig`):

```bash
KUBECONFIG=./user15-kubeconfig kubectl -n "$NAMESPACE" get pods
```
