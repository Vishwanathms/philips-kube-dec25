
After executing the below 
```bash
helm install python-app
```

This is **clean**, **exam-oriented**, and **Day-1 → Day-2 Ops** friendly.

---

# 🧪 Helm Lab Commands – `python-app`

**Release name:** `python-app`
**Namespace:** `default` (change if required)

---

## 1️⃣ Helm Pre-Checks (Mandatory)

```bash
helm version
kubectl version --short
```

---

## 2️⃣ Install the Chart (Student Starting Point)

```bash
helm install python-app ./python-app
```

Verify install:

```bash
helm list
```

---

## 3️⃣ List Helm Releases

### List all releases (current namespace)

```bash
helm list
```

### List releases in all namespaces

```bash
helm list -A
```

### Filter by name

```bash
helm list | grep python-app
```

---

## 4️⃣ Helm Release Status

```bash
helm status python-app
```

Shows:

* Deployment status
* Resources created
* Notes (from NOTES.txt)

---

## 5️⃣ Get Helm Values (VERY IMPORTANT FOR LAB)

### User-supplied values only

```bash
helm get values python-app
```

Expected output (if no overrides used):

```
USER-SUPPLIED VALUES:
null
```

---

### All effective values (DEFAULT + OVERRIDES)

```bash
helm get values python-app --all
```

👉 **THIS IS THE REAL RUNTIME CONFIG**

---

### Show chart default values (before install)

```bash
helm show values ./python-app
```

---

## 6️⃣ View Generated Kubernetes Manifests

```bash
helm get manifest python-app
```

Explain to students:

> This YAML is what Kubernetes actually receives.

---

## 7️⃣ Helm History (Release Revisions)

```bash
helm history python-app
```

Example:

```
REVISION  UPDATED                  STATUS      CHART
1         ...                      superseded  python-app-0.1.0
2         ...                      superseded  python-app-0.1.0
3         ...                      deployed    python-app-0.1.0
```

---

## 8️⃣ Helm Upgrade (Day-2 Operations)

### Upgrade without changing values

```bash
helm upgrade python-app ./python-app
```

✔ Revision increases
✔ Values remain unchanged

---

### Upgrade with new values

```bash
helm upgrade python-app ./python-app \
--set replicaCount=5 \
--set image.tag=2.0
```

Verify:

```bash
helm get values python-app
```

---

## 9️⃣ Helm Rollback (CORE LAB STEP)

### Roll back to previous revision

```bash
helm rollback python-app 2
```

Verify:

```bash
helm status python-app
helm history python-app
```

---

### Rollback and wait for completion

```bash
helm rollback python-app 1 --wait
```

---

## 🔟 Dry-Run & Debug (EXAM FAVORITE ⭐)

### Dry-run install

```bash
helm install python-app ./python-app \
--dry-run --debug
```

### Dry-run upgrade

```bash
helm upgrade python-app ./python-app \
--dry-run --debug
```

---

## 1️⃣1️⃣ Test Template Rendering

```bash
helm template python-app ./python-app
```

(Shows YAML without installing)

---

## 1️⃣2️⃣ Notes & Help

```bash
helm get notes python-app
```

Explain:

> NOTES.txt guides users how to access the app.

---

## 1️⃣3️⃣ Uninstall / Cleanup

```bash
helm uninstall python-app
```

Verify:

```bash
helm list
```

---

## 🧠 Key Student Takeaways (VERY IMPORTANT)

| Command                 | Purpose              |
| ----------------------- | -------------------- |
| `helm list`             | List releases        |
| `helm get values`       | User overrides       |
| `helm get values --all` | Actual values in use |
| `helm history`          | Release revisions    |
| `helm rollback`         | Roll back release    |
| `helm get manifest`     | Generated YAML       |

---
