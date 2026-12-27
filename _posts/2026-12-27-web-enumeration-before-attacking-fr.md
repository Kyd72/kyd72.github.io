---
lang: fr
title: "Énumération web : quoi regarder avant d'attaquer"
permalink: /posts/web-enumeration-before-attacking/
date: 2026-12-27 09:00:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, enumeration, ffuf]
description: "Hôtes virtuels, découverte de contenu, technologies et lecture du code source, dans un ordre qui évite de passer à côté de l'application."
---

## Quand l'utiliser

Sur chaque port HTTP ou HTTPS, pas seulement 80 et 443. Le but est de savoir ce qu'est l'application, sur quoi elle tourne et ce qu'elle accepte en entrée, avant d'envoyer la première charge.

## Commandes rapides

Premier contact : en-têtes, technologies, et noms présents dans le certificat :

```bash
export IP=10.10.10.10
curl -skI http://$IP/
whatweb -a 3 http://$IP/
openssl s_client -connect $IP:443 </dev/null 2>/dev/null | openssl x509 -noout -subject -ext subjectAltName
```

Hôtes virtuels. Ajoutez chaque nom trouvé dans `/etc/hosts`, puis cherchez-en d'autres :

```bash
echo "10.10.10.10 corp.local" | sudo tee -a /etc/hosts
ffuf -w /usr/share/seclists/Discovery/DNS/subdomains-top1million-20000.txt \
  -u http://corp.local/ -H "Host: FUZZ.corp.local" -ac
```

Contenu, avec des extensions adaptées à la technologie :

```bash
ffuf -w /usr/share/seclists/Discovery/Web-Content/raft-medium-directories.txt -u http://corp.local/FUZZ -ac
ffuf -w /usr/share/seclists/Discovery/Web-Content/raft-medium-words.txt -u http://corp.local/FUZZ -e .php,.txt,.bak,.zip -ac
curl -s http://corp.local/robots.txt
curl -s http://corp.local/.git/HEAD
```

Paramètres d'une page qui semble ne rien faire :

```bash
ffuf -w /usr/share/seclists/Discovery/Web-Content/burp-parameter-names.txt -u "http://corp.local/page.php?FUZZ=test" -ac
```

## Comment ça marche

Une même adresse peut servir plusieurs sites, et le serveur choisit avec l'en-tête `Host`. Par IP, on tombe souvent sur une page par défaut alors que la vraie application ne répond qu'à son nom. C'est pourquoi les noms passent avant les dossiers : chercher du contenu sur le mauvais hôte ne donne rien.

`-ac` laisse ffuf apprendre à quoi ressemble une réponse « introuvable » et la masquer. Sans cette option, un site qui renvoie 200 pour tout remplit l'écran.

Ce qu'il faut noter pour chaque application :

| Élément | Où regarder | À quoi ça sert |
|---|---|---|
| Produit et version | pied de page, `readme`, `changelog`, code source | vulnérabilités connues |
| Langage | extensions, cookies (`PHPSESSID`, `JSESSIONID`), en-têtes | savoir quelles attaques ont un sens |
| Entrées | formulaires, paramètres, cookies, en-têtes, JSON | quoi tester |
| Routes cachées | fichiers JavaScript, `robots.txt`, plan du site | pages sans aucun lien |
| Noms | pages d'auteurs, commentaires, adresses e-mail | une liste d'utilisateurs |

### Un dossier .git exposé

Si `/.git/HEAD` répond `ref: refs/heads/...`, on peut en général reconstruire le code source, historique compris. Un mot de passe retiré de la dernière version est toujours dans une plus ancienne :

```bash
git-dumper http://corp.local/.git/ ./site
git -C site log --oneline
git -C site log -p | grep -iE "passw|secret|token"
```

## Erreurs fréquentes

- **Ne tester que par IP.** Cherchez d'abord des noms dans les redirections et les certificats.
- **Une seule liste, un seul niveau.** Relancez la découverte dans chaque dossier trouvé, puis encore une fois avec une session après connexion.
- **Ignorer les 401 et les 403.** Ils prouvent que quelque chose existe.
- **Sauter le code source.** Les commentaires et le JavaScript donnent souvent la version ou une route d'API en quelques secondes.
- **Oublier les identifiants par défaut.** Sur un produit connu, essayez une fois ceux de la documentation avant toute chose complexe.

## Détection et atténuation

- Retirer `.git`, les sauvegardes et les archives de la racine web, et interdire l'accès aux fichiers cachés dans la configuration du serveur.
- Ne pas compter sur un nom ou un chemin non publié pour protéger une page d'administration : la restreindre par le réseau et l'authentification.
- Masquer les bannières de version. Cela ne corrige rien, mais ralentit le tri automatique.
- Alerter sur un fort taux de 404 depuis une même source, et sur de nombreuses valeurs différentes de `Host`.

## Références

- [ffuf](https://github.com/ffuf/ffuf)
- [OWASP Web Security Testing Guide](https://owasp.org/www-project-web-security-testing-guide/)
- [MITRE ATT&CK T1595 : Active Scanning](https://attack.mitre.org/techniques/T1595/)
