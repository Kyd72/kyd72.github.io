---
lang: fr
title: "L'API derrière une application mobile"
permalink: /posts/the-api-behind-a-mobile-app/
date: 2026-12-28 10:10:00 +0100
categories: [Mobile Security, Mobile Testing]
tags: [mobile, api, web, access-control]
description: "L'application est la porte, les données sont derrière. Lister les routes, puis poser la même question à chacune : qui vérifie que c'est à moi ?"
---

## Quand l'utiliser

Dès que vous voyez les requêtes de l'application. Si ce n'est pas encore le cas, commencez par [le trafic et l'épinglage](/posts/android-traffic-and-certificate-pinning/).

## Commandes rapides

Le code révèle des routes que les écrans ne montrent jamais. La dernière ligne vise Retrofit, une bibliothèque très courante sur Android :

```bash
jadx -d src app.apk
grep -rhoE 'https?://[A-Za-z0-9./_-]+' src | sort -u | grep -vE 'android\.com|w3\.org|google\.com/'
grep -rhoE '@(GET|POST|PUT|PATCH|DELETE)\("[^"]*"\)' src/sources | sort -u
```

Ensuite, le test le plus rentable, avec deux comptes, A possédant la commande 1001 :

```bash
curl -s -H "Authorization: Bearer $TOKEN_A" https://api.corp.local/v1/orders/1001
curl -s -H "Authorization: Bearer $TOKEN_B" https://api.corp.local/v1/orders/1001
curl -s https://api.corp.local/v1/orders/1001
```

La première réponse doit réussir. Les deux autres doivent échouer.

## Comment ça marche

Le développeur contrôle les écrans de l'application, et a tendance à penser que personne n'enverra autre chose. Un bouton indisponible n'est pas un refus : seule la réponse du serveur compte.

| Test | Question | Nom habituel |
|---|---|---|
| changer l'identifiant | puis-je lire ce qui est à un autre ? | BOLA, IDOR |
| appeler une route d'administration | le serveur vérifie-t-il mon rôle ? | BFLA |
| ajouter des champs | accepte-t-il ce que l'écran ne propose pas ? | mass assignment |
| rejouer après déconnexion | la session est-elle vraiment fermée ? | gestion de session |
| répéter 100 fois | y a-t-il une limite ? | rate limiting |

### Ajouter des champs

Lisez un objet, notez les champs qu'il renvoie, puis renvoyez-les dans une modification :

```json
{ "name": "Test", "role": "admin", "isPremium": true }
```

Relisez l'objet ensuite. Une réponse `200` ne veut pas dire que le champ a été pris en compte.

### Les anciennes versions

Tout le monde ne met pas à jour une application mobile le même jour. L'API garde donc d'anciennes versions, parfois avec moins de contrôles. Comparez `/v1/` et `/v2/` pour la même action, et gardez un ancien APK si le client en fournit un.

### Les clés trouvées dans le code

| Clé | À vérifier |
|---|---|
| Google Maps | restreinte au nom et à la signature de l'application ? |
| Firebase | les règles de la base exigent-elles un utilisateur authentifié ? |
| service privé (paiement, SMS, cloud) | elle ne devrait jamais être là : signalez-la tout de suite |

Une clé Firebase dans une application est normale : elle identifie le projet. Ce sont les règles d'accès qui protègent les données.

Pour les jetons, voir [JWT](/posts/jwt-what-the-signature-protects/).

## Erreurs fréquentes

- **S'arrêter une fois l'épinglage contourné.** C'est le début du test.
- **Essayer des identifiants au hasard en production.** Utilisez deux comptes qui vous appartiennent.
- **Essayer une clé trouvée sur un service tiers.** Il est peut-être hors périmètre. Demandez d'abord.
- **Se fier aux identifiants aléatoires.** Un UUID est difficile à deviner, mais il ne remplace pas un contrôle : il apparaît souvent dans une autre réponse.

## Détection et atténuation

- Vérifier sur le serveur, pour chaque objet, qu'il appartient à l'appelant. Un test par route, avec deux comptes, évite que la faille revienne.
- Lister explicitement les champs acceptés, et refuser les autres.
- Fixer une date de fin aux anciennes versions, et exiger une version minimale de l'application.
- Limiter les requêtes par compte, pas seulement par adresse.
- Alerter quand un compte lit beaucoup d'identifiants à la suite ou reçoit une série de `403`.

## Références

- [OWASP API Security Top 10](https://api-security.owasp.org/editions/2023/en/0x11-t10/)
- [Firebase : clés d'API](https://firebase.google.com/docs/projects/api-keys)
- [CWE-639 : Authorization Bypass Through User-Controlled Key](https://cwe.mitre.org/data/definitions/639.html)
