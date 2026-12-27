---
lang: en
title: "Kubernetes: what a pod can do"
date: 2026-12-27 16:40:00 +0100
categories: [Cloud Security, Containers]
tags: [kubernetes, containers, cloud, rbac]
description: "Read the token of a pod, ask the cluster what it allows, and spot the four rights that lead to the whole cluster."
---

## When to use this

When you have a shell in a container and the `KUBERNETES_SERVICE_HOST` variable exists, or when you have a `kubeconfig` file to audit.

## Quick commands

From a pod, without `kubectl`:

```bash
D=/var/run/secrets/kubernetes.io/serviceaccount
NS=$(cat $D/namespace); API=https://kubernetes.default.svc
curl -s --cacert $D/ca.crt -H "Authorization: Bearer $(cat $D/token)" $API/api/v1/namespaces/$NS/pods | head -20
```

With `kubectl`:

```bash
kubectl auth can-i --list
kubectl auth can-i create pods
kubectl auth can-i get secrets
kubectl auth can-i create clusterrolebindings
```

## How it works

Each pod has a **service account**. Its token is often present in the pod, even if the application never uses it. The cluster checks its rights (RBAC) at each request.

By default, this account can do almost nothing. If it can do a lot, someone has added a right. That is what to look for.

Without `kubectl`, the same question is asked like this:

```bash
curl -s --cacert $D/ca.crt -H "Authorization: Bearer $(cat $D/token)" -H 'Content-Type: application/json' \
  -X POST $API/apis/authorization.k8s.io/v1/selfsubjectrulesreviews \
  -d "{\"kind\":\"SelfSubjectRulesReview\",\"apiVersion\":\"authorization.k8s.io/v1\",\"spec\":{\"namespace\":\"$NS\"}}"
```

### Four rights that lead to everything

| Right | Why |
|---|---|
| `create` on `pods` | launches a pod that mounts the node's disk, if nothing forbids it |
| `get` or `list` on `secrets` | reads the passwords and tokens of the namespace |
| `create` on `pods/exec` | enters a pod with more rights |
| `create` on role bindings, with `bind` or `escalate` | gives itself a stronger role |

`list` on secrets is as serious as `get`: the list contains the values.

The right to create a binding is not enough alone. Kubernetes refuses to let you give a role stronger than yours, unless you have `bind` or `escalate`.

### From the pod to the node

The options are the same as with [Docker](/posts/docker-from-the-container-to-the-host/): privileged mode, a host folder (`hostPath`), or sharing the host's processes. Whoever controls a node reads the tokens of **all** the pods running on it.

In a managed cluster, also check whether the pod reaches the [metadata service](/posts/aws-metadata-and-temporary-keys/): it would give it the rights of the node in the cloud.

### Secrets

They are encoded in base64, not encrypted. Anyone who can read the object reads the password. Encryption at rest protects the storage of the cluster, not a request with the right permission.

## Common mistakes

- **Stopping at a refusal in one namespace.** Rights may exist in another: add `-n`.
- **Using `-k` instead of the certificate.** It is provided next to the token.
- **Creating a pod in production to prove the point.** `can-i` and reading the policies are enough in an audit.
- **Forgetting the kubelet.** Port 10250 of a node may accept requests without authentication if it is badly configured.

## Detection and mitigation

Find the strongest bindings, the exposed pods and the namespaces without protection:

```bash
kubectl get clusterrolebindings -o wide | grep -E 'cluster-admin|system:(anonymous|unauthenticated|authenticated|serviceaccounts)'
kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{" "}{.spec.containers[*].securityContext.privileged}{" "}{.spec.volumes[*].hostPath.path}{"\n"}{end}' | awk 'NF>1'
kubectl get ns -L pod-security.kubernetes.io/enforce
```

- Create one service account per application, and do not mount the token if it is not used.
- Forbid `*` in roles, and reserve `cluster-admin` for a few people.
- Apply the `restricted` level of *Pod Security Admission*. Start with a warning, without blocking:

```bash
kubectl label namespace <NAMESPACE> pod-security.kubernetes.io/warn=restricted
```

- Write pods that comply with it:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app
spec:
  automountServiceAccountToken: false
  containers:
    - name: app
      image: registry.corp.local/app:1.4.2
      securityContext:
        runAsNonRoot: true
        allowPrivilegeEscalation: false
        readOnlyRootFilesystem: true
        capabilities:
          drop: [ALL]
        seccompProfile:
          type: RuntimeDefault
```

- Add network policies: by default, every pod can talk to all the others.
- Enable the audit log, and alert on `pods/exec`, on reading secrets, and on requests from `system:anonymous`.

## References

- [Kubernetes: RBAC good practices](https://kubernetes.io/docs/concepts/security/rbac-good-practices/)
- [Kubernetes: Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [MITRE ATT&CK: Containers matrix](https://attack.mitre.org/matrices/enterprise/containers/)
