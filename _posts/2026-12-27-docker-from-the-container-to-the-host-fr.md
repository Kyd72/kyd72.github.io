---
lang: fr
title: "Docker : du conteneur à l'hôte"
permalink: /posts/docker-from-the-container-to-the-host/
date: 2026-12-27 16:30:00 +0100
categories: [Cloud Security, Containers]
tags: [docker, containers, linux, privilege-escalation]
description: "Savoir où vous êtes, trouver l'option qui affaiblit l'isolation, et comprendre pourquoi le groupe docker vaut root."
---

## Quand l'utiliser

Dans deux situations à ne pas confondre : vous êtes **dans** un conteneur et voulez savoir si vous pouvez en sortir, ou vous êtes **sur l'hôte** avec un compte qui peut utiliser Docker.

## Commandes rapides

Où suis-je ?

```bash
ls -la /.dockerenv /run/.containerenv 2>/dev/null
cat /proc/1/comm; hostname
grep -E ' / ' /proc/self/mountinfo
```

`/.dockerenv`, une racine `overlay` et un processus 1 qui n'est ni `systemd` ni `init` indiquent un conteneur. Ne vous fiez pas à `/proc/1/cgroup` : sur les systèmes récents, il n'affiche plus le mot `docker`.

Si vous êtes dedans, cherchez ce qui affaiblit l'isolation :

```bash
grep CapEff /proc/self/status
ls -la /var/run/docker.sock 2>/dev/null
grep -vE ' (proc|sysfs|tmpfs|devpts|mqueue|cgroup2?|overlay) ' /proc/mounts
ls /dev | wc -l
env | grep -iE 'pass|secret|token|key'
```

## Comment ça marche

Un conteneur est un processus ordinaire de l'hôte, dont la vue est restreinte. Il a **le même noyau**. Être root dedans n'est pas être root sur l'hôte, tant que rien n'a été ouvert.

| Ce que je trouve | Ce que ça permet |
|---|---|
| la socket Docker | demander à l'hôte un nouveau conteneur, avec tout d'ouvert |
| `--privileged` | accéder aux disques de l'hôte |
| un dossier de l'hôte monté en écriture | le modifier, par exemple un script lancé par root |
| `CAP_SYS_ADMIN`, `CAP_SYS_PTRACE` | selon le reste des réglages |
| des secrets dans les variables | aller ailleurs, sans sortir |
| rien | le noyau, en dernier recours |

### La socket

```bash
curl -s --unix-socket /var/run/docker.sock http://localhost/version
```

Si la version s'affiche, vous parlez au Docker de l'hôte, **qui tourne en root**. Demander un conteneur qui monte `/` suffit pour tout lire ou modifier.

Ce montage est souvent volontaire : des outils de supervision ou de déploiement en ont besoin. En lecture seule, il ne protège pas plus : « lecture seule » concerne le fichier de la socket, pas les requêtes.

### Le mode privilégié

Toutes les restrictions sont levées, et les disques de l'hôte sont visibles dans `/dev` :

```bash
lsblk 2>/dev/null || cat /proc/partitions
mkdir -p /mnt/host && mount -o ro /dev/<PARTITION> /mnt/host && ls /mnt/host
```

Montez-le en lecture seule. Le même disque, déjà utilisé par l'hôte, peut être abîmé par une écriture.

`CapEff` aide à reconnaître ce mode : `000001ffffffffff` veut dire toutes les capacités, `00000000a80425fb` l'ensemble par défaut.

### Sur l'hôte : le groupe docker

```bash
id -nG
docker run --rm -v /:/host:ro alpine head -1 /host/etc/shadow
```

Un compte de ce groupe peut faire ce que fait root, sans mot de passe et sans ligne dans les journaux de `sudo`. C'est documenté par Docker. Traitez ce groupe comme un groupe d'administrateurs.

## Erreurs fréquentes

- **Monter `/` sur `/mnt` depuis un conteneur privilégié.** Vous obtenez la racine du conteneur, pas celle de l'hôte. Passez par le disque.
- **Commencer par un exploit noyau.** Il peut faire tomber l'hôte, et tous les conteneurs avec.
- **Croire que sortir est le but.** Un mot de passe de base de données dans une variable vaut souvent plus.
- **Laisser le conteneur de test derrière soi.** `--rm` le supprime.

## Détection et atténuation

Passez en revue ce qui tourne :

```bash
docker ps -q | xargs docker inspect --format \
  '{% raw %}{{.Name}} privileged={{.HostConfig.Privileged}} caps={{.HostConfig.CapAdd}} net={{.HostConfig.NetworkMode}} mounts={{range .Mounts}}{{.Source}} {{end}}{% endraw %}'
```

- Ne jamais monter la socket dans un conteneur applicatif. Si un outil en a besoin, placer un proxy filtrant entre les deux.
- Interdire `--privileged`. Retirer toutes les capacités (`--cap-drop ALL`), puis ajouter les nécessaires.
- Tourner avec un utilisateur non root, `--security-opt no-new-privileges` et un système de fichiers en lecture seule.
- Utiliser Docker en mode *rootless* ou les espaces de noms utilisateur, pour que root dans le conteneur ne soit personne dehors.
- Ne pas mettre de secret dans une image ou une variable. Une image garde ses couches supprimées.
- Alerter sur un conteneur lancé avec `/` monté ou en mode privilégié.

## Références

- [Docker : sécurité](https://docs.docker.com/engine/security/)
- [OWASP : Docker Security](https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html)
- [MITRE ATT&CK T1611 : Escape to Host](https://attack.mitre.org/techniques/T1611/)
