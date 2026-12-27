---
lang: fr
title: "WinRM, RDP et SSH : utiliser les identifiants trouvés"
permalink: /posts/winrm-rdp-and-ssh-using-what-you-found/
date: 2026-12-27 12:40:00 +0100
categories: [OSCP Notes, Services]
tags: [oscp, winrm, rdp, ssh, lateral-movement]
description: "Un mot de passe valide n'est pas un droit d'accès. Quel service accepte un hash, et pourquoi un même compte ne marche que sur un port."
---

## Quand l'utiliser

Dès que vous avez un mot de passe, un hash, un ticket ou une clé. La question n'est plus « est-il valide ? » mais « où ouvre-t-il une session ? ».

## Commandes rapides

Testez un compte partout :

```bash
nxc winrm 10.10.10.0/24 -u user -p 'password' --continue-on-success
nxc rdp 10.10.10.0/24 -u user -p 'password' --continue-on-success
nxc ssh 10.10.10.0/24 -u user -p 'password' --continue-on-success
```

Ouvrez ensuite la session. WinRM (5985, 5986) :

```bash
evil-winrm -i 10.10.10.10 -u user -p 'password'
evil-winrm -i 10.10.10.10 -u admin -H <NT_HASH>
KRB5CCNAME=user.ccache evil-winrm -i srv01.corp.local -r CORP.LOCAL
```

RDP (3389) :

```bash
xfreerdp3 /v:10.10.10.10 /d:corp.local /u:user /p:'password' /cert:ignore +clipboard
xfreerdp3 /v:10.10.10.10 /u:admin /pth:<NT_HASH> /cert:ignore
```

SSH (22) :

```bash
chmod 600 id_ed25519
ssh -i id_ed25519 -o IdentitiesOnly=yes user@10.10.10.10
ssh -v user@10.10.10.10
```

## Comment ça marche

| | WinRM | RDP | SSH |
|---|---|---|---|
| Qui peut entrer | Administrateurs, Remote Management Users | Administrateurs, Remote Desktop Users | selon `sshd_config` |
| Mot de passe | oui | oui | si autorisé |
| Hash NT | oui | seulement en mode *Restricted Admin* | non |
| Ticket Kerberos | oui | oui | si configuré |
| Clé | certificat client | non | oui |

### Lire le résultat de NetExec

- `[+]` seul : le mot de passe est bon, **mais** ce compte n'a peut-être pas le droit d'entrer ici.
- `[+]` avec `(Pwn3d!)` : on peut ouvrir une session.
- `[-]` : refus. Avant d'abandonner, essayez le compte local (`--local-auth`) et les autres services.

Un compte refusé en WinRM peut être parfaitement valide en SMB ou en LDAP. Notez chaque résultat, service par service.

### Pourquoi un hash est refusé en RDP

RDP envoie normalement le mot de passe à la machine distante, et un hash ne peut pas le remplacer. Le mode *Restricted Admin* évite cet envoi, et accepte donc un hash, pour les administrateurs seulement. `0` veut dire actif, une valeur absente veut dire inactif :

```bat
reg query "HKLM\System\CurrentControlSet\Control\Lsa" /v DisableRestrictedAdmin
```

L'activer pour un test affaiblit la machine : seulement avec l'accord du client, et remettez-le ensuite en place.

### Le double saut

Dans une session WinRM, l'accès à un autre serveur échoue avec « accès refusé », alors que le compte en a le droit. Votre mot de passe n'est pas sur cette machine, elle ne peut donc pas le présenter plus loin. Redonnez les identifiants dans la commande, ou allez directement sur le deuxième serveur.

## Erreurs fréquentes

- **Tester un mot de passe sur tout le réseau sans regarder le seuil de verrouillage.** Voir [l'énumération SMB](/posts/smb-enumeration-with-and-without-credentials/).
- **Une clé SSH aux permissions trop ouvertes.** SSH l'ignore. D'où `chmod 600`.
- **« Too many authentication failures ».** Votre agent SSH propose toutes vos clés. `IdentitiesOnly=yes` règle le problème.
- **Déconnecter un utilisateur en RDP.** Sur un poste de travail, une seule session est active. Regardez d'abord qui est connecté.
- **Une adresse IP avec Kerberos.** Le ticket demande le nom complet.

## Détection et atténuation

- Réserver ces ports aux machines d'administration, et ne jamais exposer RDP ou WinRM sur internet.
- Exiger l'authentification au niveau du réseau en RDP, plusieurs facteurs pour les administrateurs, et des clés plutôt que des mots de passe en SSH.
- Utiliser LAPS, pour qu'un mot de passe local n'ouvre pas toutes les machines.
- Suivre l'événement 4624 (type 3 pour WinRM, type 10 pour RDP) et les 4625 en rafale, surtout un compte qui essaie beaucoup de machines.

## Références

- [evil-winrm](https://github.com/Hackplayers/evil-winrm)
- [Restricted Admin et Remote Credential Guard (Microsoft)](https://learn.microsoft.com/windows/security/identity-protection/remote-credential-guard)
- [Le double saut en PowerShell (Microsoft)](https://learn.microsoft.com/powershell/scripting/security/remoting/ps-remoting-second-hop)
- [MITRE ATT&CK T1021 : Remote Services](https://attack.mitre.org/techniques/T1021/)
