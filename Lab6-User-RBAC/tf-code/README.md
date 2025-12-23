# EKS User with Pod Read-Only Access - Terraform

This Terraform configuration creates an IAM user with read-only access to pods in a specific Kubernetes namespace on an EKS cluster.

## What This Creates

1. **IAM User** (`user15`) with minimal AWS permissions
2. **IAM Access Keys** for the user
3. **IAM Policy** allowing EKS cluster describe operations
4. **Kubernetes Namespace** (`u15`) 
5. **Kubernetes Role** with pod read-only permissions (get, list, watch pods and logs)
6. **Kubernetes RoleBinding** mapping the IAM user to the Kubernetes role
7. **AWS Auth ConfigMap Update** to map IAM user to Kubernetes RBAC

## Prerequisites

- Terraform >= 1.0
- AWS CLI configured with admin access
- kubectl configured with EKS admin access
- Existing EKS cluster

## User Permissions

The created user will have:

### AWS Permissions
- `eks:DescribeCluster` - View cluster details
- `eks:ListClusters` - List EKS clusters

### Kubernetes Permissions (in namespace `u15` only)
- `get`, `list`, `watch` pods
- `get`, `list` pod logs

### Denied Actions
- Cannot create, update, or delete pods
- Cannot access other namespaces
- Cannot access other Kubernetes resources (deployments, services, etc.)
- No admin access to EKS or AWS

## Usage

### 1. Configure Variables

Copy the example variables file and update with your cluster details:

```bash
cd Lab6/tf-code
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`:
```hcl
cluster_name = "your-actual-eks-cluster-name"
user_name    = "user15"
namespace    = "u15"
aws_region   = "us-east-1"
```

### 2. Initialize Terraform

```bash
terraform init
```

### 3. Review the Plan

```bash
terraform plan
```

### 4. Apply the Configuration

```bash
terraform apply
```

### 5. Get User Credentials

After successful apply:

```bash
# Get access key ID
terraform output access_key_id

# Get secret access key (sensitive)
terraform output -raw secret_access_key

# Get setup instructions
terraform output user_setup_instructions
```

## Testing the User Access

### As the New User

1. Configure AWS credentials:
```bash
aws configure --profile user15
# Enter the access key ID and secret from terraform outputs
```

2. Update kubeconfig:
```bash
aws eks update-kubeconfig --region us-east-1 --name your-cluster-name --profile user15
```

3. Test allowed operations:
```bash
# Should work - list pods in u15 namespace
kubectl get pods -n u15

# Should work - get pod logs
kubectl logs <pod-name> -n u15

# Should work - describe a pod
kubectl describe pod <pod-name> -n u15
```

4. Test denied operations:
```bash
# Should be DENIED - access other namespace
kubectl get pods -n default

# Should be DENIED - create resources
kubectl run nginx --image=nginx -n u15

# Should be DENIED - delete pods
kubectl delete pod <pod-name> -n u15

# Should be DENIED - access other resources
kubectl get deployments -n u15
kubectl get services -n u15
```

## Architecture

```
┌─────────────────┐
│   IAM User      │
│   (user15)      │
└────────┬────────┘
         │
         │ AWS IAM Auth
         │
┌────────▼────────────────────────────────┐
│   EKS Cluster                           │
│  ┌──────────────────────────────────┐   │
│  │  aws-auth ConfigMap              │   │
│  │  (maps IAM user to k8s user)     │   │
│  └──────────────┬───────────────────┘   │
│                 │                        │
│  ┌──────────────▼───────────────────┐   │
│  │  Namespace: u15                  │   │
│  │  ┌───────────────────────────┐   │   │
│  │  │  Role: pod-readonly       │   │   │
│  │  │  - get/list/watch pods    │   │   │
│  │  │  - get/list pod logs      │   │   │
│  │  └─────────┬─────────────────┘   │   │
│  │            │                      │   │
│  │  ┌─────────▼─────────────────┐   │   │
│  │  │  RoleBinding              │   │   │
│  │  │  User: user15 → Role      │   │   │
│  │  └───────────────────────────┘   │   │
│  └──────────────────────────────────┘   │
└─────────────────────────────────────────┘
```

## Cleanup

To remove all created resources:

```bash
terraform destroy
```

**Note**: This will delete the IAM user and revoke all access. Make sure to back up any necessary information first.

## Security Notes

- The secret access key is only shown once during `terraform apply`
- Store credentials securely (use AWS Secrets Manager or similar in production)
- The user has minimal AWS permissions (only EKS describe)
- Kubernetes permissions are limited to a single namespace
- Consider using temporary credentials or AWS SSO in production
- Review and rotate access keys regularly

## Customization

To modify permissions, edit the following in `main.tf`:

1. **AWS Permissions**: Modify the `aws_iam_policy.eks_describe_cluster` resource
2. **Kubernetes Permissions**: Modify the `kubernetes_role.pod_readonly` rules
3. **Additional Resources**: Add more Kubernetes resources (ConfigMaps, Secrets, etc.) to the role

## Troubleshooting

### "Unauthorized" or "Access Denied" errors

1. Verify the user is correctly mapped in aws-auth:
```bash
kubectl get configmap aws-auth -n kube-system -o yaml
```

2. Check role and rolebinding:
```bash
kubectl get role pod-readonly -n u15 -o yaml
kubectl get rolebinding pod-readonly-binding -n u15 -o yaml
```

### Cannot assume role

Ensure your current AWS credentials have admin access to both AWS and EKS to run this Terraform configuration.

## Additional Resources

- [EKS User Guide - Managing Users](https://docs.aws.amazon.com/eks/latest/userguide/add-user-role.html)
- [Kubernetes RBAC Documentation](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
