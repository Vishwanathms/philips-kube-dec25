# Troubleshooting Playbook: AWS Load Balancer Controller / ALB Ingress on EKS

## Symptom A: `kubectl get ingress` shows `CLASS <none>` and empty `ADDRESS`
### Checks
1) Does IngressClass exist?
```bash
kubectl get ingressclass
```
- Ensure `alb` exists.

2) Does your Ingress explicitly bind to class?
- Ensure in Ingress YAML:
```yaml
spec:
  ingressClassName: alb
```

3) Describe ingress for events/errors:
```bash
kubectl describe ingress -n <ns> <name>
```

---

## Symptom B: Helm release shows deployed, but no controller pods
### Checks
```bash
helm list -n kube-system | grep load-balancer
kubectl get deploy -n kube-system | grep load-balancer
kubectl describe deploy -n kube-system aws-load-balancer-controller
kubectl get rs -n kube-system | grep load-balancer
```

### Fix
- Reconcile with upgrade (forces updates):
```bash
helm upgrade aws-load-balancer-controller eks/aws-load-balancer-controller -n kube-system ... --force
```
- If still broken:
```bash
helm uninstall aws-load-balancer-controller -n kube-system
helm install aws-load-balancer-controller eks/aws-load-balancer-controller -n kube-system ...
```

---

## Symptom C: Controller logs show IMDS / VPC ID discovery timeout
Log pattern:
- `failed to fetch VPC ID from instance metadata`
- `ec2imds ... context deadline exceeded`

Cause:
- Pod cannot access EC2 instance metadata (IMDS) due to node hardening, IMDSv2 requirements, routing rules, or environment restrictions.

Fix:
- Provide VPC ID explicitly:
```bash
VPC_ID=$(aws eks describe-cluster --name <cluster> --region <region> --query "cluster.resourcesVpcConfig.vpcId" --output text)
helm upgrade aws-load-balancer-controller eks/aws-load-balancer-controller -n kube-system ... --set vpcId=$VPC_ID
```

---

## Symptom D: `AccessDenied` in controller logs
Cause:
- IRSA role missing permissions, wrong trust policy, or ServiceAccount missing role annotation.

Checks:
```bash
kubectl describe sa -n kube-system aws-load-balancer-controller
aws iam list-attached-role-policies --role-name AmazonEKSLoadBalancerControllerRole
```

Fix:
- Ensure SA has:
  `eks.amazonaws.com/role-arn: arn:aws:iam::<acct>:role/<role>`
- Ensure role has controller policy attached
- Ensure trust policy `sub` matches:
  `system:serviceaccount:kube-system:aws-load-balancer-controller`

---

## Symptom E: Subnet discovery errors / unable to resolve subnets
Cause:
- Missing required subnet tags.

Required tags (typical):
- Public subnets: `kubernetes.io/role/elb=1`
- Internal subnets: `kubernetes.io/role/internal-elb=1`
- Cluster tag: `kubernetes.io/cluster/<cluster-name>=shared` (or owned)

Fix:
- Add tags in AWS VPC console (Subnets → Tags) or via IaC.

---

## Symptom F: TargetGroupBinding errors / health check failures
Checks:
- Service ports/targetPorts correct
- Pods ready and serving HTTP
- Security groups allow traffic (if using instance targets)
- For `target-type: ip`, ensure pod networking reachable and SG rules set by controller

Commands:
```bash
kubectl get svc -n <ns>
kubectl get endpoints -n <ns> <svc>
kubectl get pods -n <ns> -o wide
kubectl describe targetgroupbinding -n <ns>
```

---

## Quick Decision Tree
1) `kubectl get ingress` shows CLASS <none> → add `spec.ingressClassName: alb`
2) No controller pods → fix Helm/Deployment/ServiceAccount
3) IMDS timeout → set `vpcId` via Helm upgrade
4) AccessDenied → fix IRSA (annotation, trust policy, attached policy)
5) Subnet errors → fix subnet tags
