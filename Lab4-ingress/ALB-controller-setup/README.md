# ALB on EKS – Consolidated Notes + Lab Assets (Generated 2025-12-23)

This zip contains:
- `CHAT_CONSOLIDATED.md` – consolidated conversation outcomes (commands, fixes, reasoning)
- `GUIDE_ENABLE_ALB_ON_EKS.md` – step-by-step enablement guide (manual IRSA, Helm, verification)
- `TROUBLESHOOTING_PLAYBOOK.md` – troubleshooting decision tree + common error → fix mappings
- `manifests/` – example Kubernetes YAMLs:
  - `ingressclass-alb.yaml` – IngressClass for ALB (if needed)
  - `ingress-basic-path.yaml` – /py1 and /py2 path routing (ALB Ingress)
  - `ingress-canary-weighted.yaml` – ALB canary (90/10) using forward action
  - `apps/` – simple python HTTP apps + services for py1/py2 + canary
