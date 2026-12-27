---
lang: fr
title: "Kubernetes : ce que peut faire un pod"
permalink: /posts/kubernetes-what-a-pod-can-do/
date: 2026-12-27 16:40:00 +0100
categories: [Cloud Security, Containers]
tags: [kubernetes, containers, cloud, rbac]
description: "Lire le jeton d'un pod, demander au cluster ce qu'il permet, et repérer les quatre droits qui mènent à tout le cluster."
---

## Quand l'utiliser

Quand vous avez un shell dans un conteneur et que la variable `KUBERNETES_SERVICE_HOST` existe, ou quand vous avez un fichier `kubeconfig` à auditer.

## Commandes rapides

Depuis un pod, sans `kubectl` :

```bash
D=/var/run/secrets/kubernetes.io/serviceaccount
NS=$(cat $D/namespace); API=https://kubernetes.default.svc
curl -s --cacert $D/ca.crt -H "Authorization: Bearer $(cat $D/token)" $API/api/v1/namespaces/$NS/pods | head -20
```

Avec `kubectl` :

```bash
kubectl auth can-i --list
kubectl auth can-i create pods
kubectl auth can-i get secrets
kubectl auth can-i create clusterrolebindings
```

## Comment ça marche

Chaque pod a un **compte de service**. Son jeton est souvent présent dans le pod, même si l'application ne s'en sert jamais. Le cluster vérifie ses droits (RBAC) à chaque requête.

Par défaut, ce compte ne peut presque rien faire. S'il peut beaucoup, quelqu'un a ajouté un droit. C'est ce qu'il faut chercher.

Sans `kubectl`, la même question se pose ainsi :

```bash
curl -s --cacert $D/ca.crt -H "Authorization: Bearer $(cat $D/token)" -H 'Content-Type: application/json' \
  -X POST $API/apis/authorization.k8s.io/v1/selfsubjectrulesreviews \
  -d "{\"kind\":\"SelfSubjectRulesReview\",\"apiVersion\":\"authorization.k8s.io/v1\",\"spec\":{\"namespace\":\"$NS\"}}"
```

### Quatre droits qui mènent à tout

| Droit | Pourquoi |
|---|---|
| `create` sur `pods` | lance un pod qui monte le disque du nœud, si rien ne l'interdit |
| `get` ou `list` sur `secrets` | lit les mots de passe et jetons de l'espace de noms |
| `create` sur `pods/exec` | entre dans un pod qui a plus de droits |
| `create` sur les liaisons de rôles, avec `bind` ou `escalate` | se donne un rôle plus fort |

`list` sur les secrets est aussi grave que `get` : la liste contient les valeurs.

Le droit de créer une liaison ne suffit pas seul. Kubernetes refuse que vous donniez un rôle plus fort que le vôtre, sauf si vous avez `bind` ou `escalate`.

### Du pod au nœud

Les options sont les mêmes qu'avec [Docker](/posts/docker-from-the-container-to-the-host/) : mode privilégié, dossier de l'hôte (`hostPath`), ou partage des processus de l'hôte. Qui contrôle un nœud lit les jetons de **tous** les pods qui y tournent.

Dans un cluster managé, vérifiez aussi si le pod atteint le [service de métadonnées](/posts/aws-metadata-and-temporary-keys/) : il lui donnerait les droits du nœud dans le cloud.

### Les secrets

Ils sont encodés en base64, pas chiffrés. Qui peut lire l'objet lit le mot de passe. Le chiffrement au repos protège le stockage du cluster, pas une requête qui a la bonne permission.

## Erreurs fréquentes

- **S'arrêter à un refus dans un espace de noms.** Des droits peuvent exister dans un autre : ajoutez `-n`.
- **Utiliser `-k` au lieu du certificat.** Il est fourni à côté du jeton.
- **Créer un pod en production pour prouver le point.** `can-i` et la lecture des politiques suffisent en audit.
- **Oublier le kubelet.** Le port 10250 d'un nœud peut accepter des requêtes sans authentification s'il est mal configuré.

## Détection et atténuation

Trouvez les liaisons les plus fortes, les pods exposés et les espaces de noms sans protection :

```bash
kubectl get clusterrolebindings -o wide | grep -E 'cluster-admin|system:(anonymous|unauthenticated|authenticated|serviceaccounts)'
kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}/{.metadata.name}{" "}{.spec.containers[*].securityContext.privileged}{" "}{.spec.volumes[*].hostPath.path}{"\n"}{end}' | awk 'NF>1'
kubectl get ns -L pod-security.kubernetes.io/enforce
```

- Créer un compte de service par application, et ne pas monter le jeton s'il ne sert pas.
- Interdire `*` dans les rôles, et réserver `cluster-admin` à quelques personnes.
- Appliquer le niveau `restricted` de *Pod Security Admission*. Commencez par un avertissement, sans bloquer :

```bash
kubectl label namespace <NAMESPACE> pod-security.kubernetes.io/warn=restricted
```

- Écrire des pods qui le respectent :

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

- Ajouter des politiques réseau : par défaut, chaque pod peut parler à tous les autres.
- Activer le journal d'audit, et alerter sur `pods/exec`, la lecture de secrets, et les requêtes de `system:anonymous`.

## Références

- [Kubernetes : bonnes pratiques RBAC](https://kubernetes.io/docs/concepts/security/rbac-good-practices/)
- [Kubernetes : Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [MITRE ATT&CK : matrice Containers](https://attack.mitre.org/matrices/enterprise/containers/)
