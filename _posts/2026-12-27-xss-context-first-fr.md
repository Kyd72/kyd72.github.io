---
lang: fr
title: "XSS : regarder d'abord le contexte"
permalink: /posts/xss-context-first/
date: 2026-12-27 13:00:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, xss, javascript]
description: "L'endroit où votre texte arrive dans la page décide de tout. Réfléchie, stockée ou DOM, et ce que prouve vraiment une alerte."
---

## Quand l'utiliser

Quand un texte que vous envoyez est réaffiché : recherche, profil, commentaire, message d'erreur, ticket, nom de fichier. Une XSS n'attaque pas le serveur, elle attaque **la personne qui lit la page**, ce qui devient intéressant quand cette personne est administrateur.

## Commandes rapides

Envoyez un mot unique suivi de caractères spéciaux, et voyez lesquels reviennent intacts :

```bash
curl -s 'http://10.10.10.10/search?q=zq7%22%27%3C%3E' | grep -n -o '.\{40\}zq7.\{20\}'
```

Choisissez ensuite le test qui convient à l'endroit :

```text
<script>alert(document.domain)</script>
<img src=x onerror=alert(document.domain)>
" autofocus onfocus=alert(document.domain) x="
';alert(document.domain);//
javascript:alert(document.domain)
```

## Comment ça marche

Le navigateur ne peut pas distinguer le code du site de votre texte une fois les deux dans la même page. Regardez donc le code source autour de votre mot avant d'essayer quoi que ce soit.

| Votre texte arrive | Ce qu'il vous faut | Test |
|---|---|---|
| entre deux balises | `<` et `>` | 1 ou 2 |
| dans un attribut | le guillemet de l'attribut | 3 |
| dans une chaîne JavaScript | le guillemet de la chaîne | 4 |
| dans un lien (`href`) | rien de spécial | 5 |

Si le caractère nécessaire revient en `&lt;` ou `&quot;`, ce contexte est protégé. Cherchez un autre endroit où la même valeur est affichée.

### Trois sortes

| Sorte | Où est le texte | Qui est touché |
|---|---|---|
| Réfléchie | dans la requête | qui suit votre lien |
| Stockée | dans la base de données | tous ceux qui ouvrent la page |
| DOM | dans le JavaScript du navigateur | qui suit votre lien |

Pour une XSS DOM, la réponse du serveur peut être inoffensive. Cherchez dans les scripts ce qui est lu dans l'adresse (`location.hash`, `location.search`) et écrit dans la page (`innerHTML`, `document.write`).

### Quand vous ne voyez pas le résultat

Un ticket de support est lu par quelqu'un d'autre, ailleurs. Placez une image qui pointe vers votre machine, et attendez la visite :

```bash
python3 -m http.server 8000
```

```html
<img src="http://10.10.14.5:8000/seen-by-admin">
```

Une requête avec l'agent utilisateur d'un navigateur veut dire que la page a été ouverte avec votre HTML actif.

### Ce qu'elle vaut

Un cookie marqué `HttpOnly` ne peut pas être lu par JavaScript. Mais le script agit **depuis la session de la victime** : il peut lire des pages et envoyer des formulaires en son nom. Dans un rapport, montrez cet effet, par exemple un réglage changé sur un compte de test, plutôt qu'une boîte d'alerte.

## Erreurs fréquentes

- **Essayer des listes de charges sans lire le code source.** Le contexte donne la réponse en une minute.
- **Tester `<script>` avec `innerHTML`.** Le navigateur ne l'exécute pas. L'image, oui.
- **Oublier le navigateur.** `curl` montre le code source, pas l'exécution. Confirmez dans un vrai navigateur.
- **Laisser une charge stockée en place.** De vrais utilisateurs l'exécuteront. Notez où vous l'avez mise, et retirez-la.

## Détection et atténuation

- Encoder à l'affichage, selon le contexte. Les frameworks modernes le font par défaut : cherchez les endroits où c'est contourné (`innerHTML`, `dangerouslySetInnerHTML`, `|safe`).
- Pour accepter du texte enrichi, utiliser une bibliothèque maintenue comme DOMPurify.
- Ajouter une politique de sécurité du contenu sans `unsafe-inline`, comme deuxième barrière.
- Marquer les cookies de session `HttpOnly`, `Secure` et `SameSite`.
- Collecter les rapports de violation de cette politique : ils montrent les tentatives.

## Références

- [OWASP : Cross Site Scripting Prevention](https://cheatsheetseries.owasp.org/cheatsheets/Cross_Site_Scripting_Prevention_Cheat_Sheet.html)
- [PortSwigger : XSS contexts](https://portswigger.net/web-security/cross-site-scripting/contexts)
- [CWE-79](https://cwe.mitre.org/data/definitions/79.html)
