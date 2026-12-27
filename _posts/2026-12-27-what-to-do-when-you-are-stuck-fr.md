---
lang: fr
title: "Que faire quand on est bloqué"
permalink: /posts/what-to-do-when-you-are-stuck/
date: 2026-12-27 14:40:00 +0100
categories: [OSCP Notes, Enumeration]
tags: [oscp, methodology, enumeration]
description: "Une méthode courte pour repartir : ce que j'ai, ce que je n'ai pas regardé, et quelle note ouvrir."
---

## Quand l'utiliser

Quand rien n'a avancé depuis une heure. Un blocage vient rarement d'un exploit manquant. Le plus souvent, une information a été vue et pas utilisée, ou un endroit n'a jamais été regardé.

## Commandes rapides

Pas de commande ici, mais un tableau à tenir dès le début. Une ligne par élément trouvé :

```text
| Item | Where found | Tested on | Result |
|------|-------------|-----------|--------|
| user / password | web.config | smb, winrm, mssql | smb only |
```

Une case vide dans « Tested on » est votre prochaine action.

## Comment ça marche

### Partir de ce que vous avez

| J'ai | Ensuite | Note |
|---|---|---|
| une adresse | tous les ports TCP, puis les principaux ports UDP | [Scan de ports](/posts/port-scanning-without-missing-a-service/) |
| un site web | noms, dossiers, code source, paramètres | [Énumération web](/posts/web-enumeration-before-attacking/) |
| un champ qui réagit bizarrement | base de données, système, modèle | [SQL](/posts/sql-injection-by-hand/), [commandes](/posts/command-injection-from-a-form-to-the-shell/), [SSTI](/posts/ssti-when-the-template-calculates/) |
| une lecture de fichier | fichiers de configuration, puis clés | [Inclusion de fichiers](/posts/file-inclusion-from-reading-to-execution/) |
| des noms d'utilisateurs | comptes sans pré-authentification, test prudent de mots de passe | [Roasting](/posts/kerberoasting-and-as-rep-roasting/) |
| un mot de passe | **tous** les services, **toutes** les machines | [WinRM, RDP, SSH](/posts/winrm-rdp-and-ssh-using-what-you-found/) |
| un hash | est-ce un hash NT, ou une réponse à casser ? | [Casser des hashs](/posts/cracking-hashes-and-protected-files/) |
| un shell Linux | `sudo -l`, SUID, tâches, groupes | [Sudo et SUID](/posts/sudo-and-suid-on-linux/) |
| un shell Windows | `whoami /priv`, services, identifiants | [Privilèges](/posts/windows-token-privileges/) |
| un compte du domaine | BloodHound, puis permissions, délégation, certificats | [Permissions](/posts/abusing-active-directory-permissions/) |
| une machine avec deux réseaux | un tunnel, puis reprendre à la première ligne | [Ligolo-ng](/posts/pivoting-with-ligolo-ng/) |

### Les cinq questions

1. **Ai-je scanné tous les ports ?** Les 65 535, et l'UDP.
2. **Ai-je essayé chaque mot de passe partout ?** Y compris en compte local, et pour un autre utilisateur.
3. **Ai-je utilisé les noms trouvés ?** Dans `/etc/hosts`, dans les listes d'utilisateurs, comme mots de passe.
4. **Ai-je lu, ou seulement lancé un outil ?** Rouvrez les sorties. La réponse y est souvent déjà.
5. **Ai-je recommencé avec mes nouveaux droits ?** Chaque nouveau compte voit d'autres partages, d'autres pages, un autre domaine.

### Limiter le temps

Donnez trente minutes à une piste. À la fin, écrivez en une ligne ce que vous avez essayé et pourquoi ça a échoué, puis changez. Si un exploit doit être modifié pour la troisième fois, ce n'est probablement pas le bon chemin.

Avant de quitter une piste, vérifiez que l'échec vient bien de la cible : adresse, port, architecture, pare-feu, horloge.

## Erreurs fréquentes

- **Lancer un deuxième outil qui fait la même chose.** Changez de question, pas d'outil.
- **Chercher un chemin compliqué.** Un mot de passe réutilisé passe avant un exploit mémoire.
- **Ne pas prendre de notes.** Sans trace, on essaie trois fois la même chose.
- **Ignorer un port inconnu.** Connectez-vous à la main : il est rarement là par hasard.

## Détection et atténuation

Ce tableau se lit aussi du côté de la défense. Ce qui relance un attaquant est presque toujours l'un de ces quatre points :

- un mot de passe utilisé à deux endroits ;
- un compte avec plus de droits que nécessaire ;
- un service oublié, sur un port que personne ne surveille ;
- un réseau à plat, où une machine mène à toutes les autres.

Corriger ces quatre points fait souvent plus qu'un outil supplémentaire.

## Références

- [MITRE ATT&CK : tactiques](https://attack.mitre.org/tactics/enterprise/)
- [OWASP Web Security Testing Guide](https://owasp.org/www-project-web-security-testing-guide/)
