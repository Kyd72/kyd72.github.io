---
lang: fr
title: "JWT : ce que la signature protège, et ce qu'elle ne protège pas"
permalink: /posts/jwt-what-the-signature-protects/
date: 2026-12-27 13:30:00 +0100
categories: [OSCP Notes, Web]
tags: [oscp, web, jwt, authentication]
description: "Décoder un jeton sans outil, tester si la signature est vérifiée, et attaquer un secret faible."
---

## Quand l'utiliser

Quand un cookie ou un en-tête `Authorization` contient trois blocs séparés par des points, le premier commençant par `eyJ`.

## Commandes rapides

Lisez le contenu. Aucune clé n'est nécessaire :

```bash
TOKEN='<JWT>'
python3 - "$TOKEN" <<'PY'
import sys, base64
for part in sys.argv[1].split('.')[:2]:
    print(base64.urlsafe_b64decode(part + '=' * (-len(part) % 4)).decode())
PY
```

Vérifiez si la signature est vraiment contrôlée, en l'abîmant :

```bash
curl -s -H "Authorization: Bearer $TOKEN" http://10.10.10.10/api/me
curl -s -H "Authorization: Bearer ${TOKEN%?????}AAAAA" http://10.10.10.10/api/me
```

Si les deux réponses sont identiques, le serveur ne vérifie rien : changez le contenu librement. Sinon, testez les trois erreurs classiques :

```bash
python3 jwt_tool.py "$TOKEN" -X a
hashcat -m 16500 token.txt /usr/share/wordlists/rockyou.txt
python3 jwt_tool.py "$TOKEN" -X k -pk public.pem
```

## Comment ça marche

Un jeton a un en-tête (quel algorithme), un contenu (qui vous êtes, jusqu'à quand) et une signature. La signature empêche les **modifications**. Elle ne cache rien : le contenu est lisible par tous.

| Erreur | Ce que le serveur fait mal | Condition |
|---|---|---|
| `alg: none` | accepte un jeton sans signature | bibliothèque ancienne ou mal utilisée |
| secret faible | signe avec un mot du dictionnaire | algorithme HS256, HS384 ou HS512 |
| confusion d'algorithme | utilise la clé publique comme secret HMAC | RS256 attendu, algorithme non imposé |
| `kid` | utilise ce champ dans un chemin ou une requête sans le vérifier | champ présent |
| `jku`, `x5u` | va chercher la clé à l'adresse indiquée | champ accepté |

### Le secret faible

Avec HS256, la même clé signe et vérifie. On peut la chercher hors ligne, sans rien envoyer au serveur. Une fois trouvée, signez un jeton modifié :

```bash
python3 jwt_tool.py "$TOKEN" -S hs256 -p '<SECRET>' -I -pc role -pv admin
```

### La confusion d'algorithme

Avec RS256, le serveur vérifie avec une clé **publique**. S'il laisse le jeton choisir l'algorithme, un jeton en HS256 sera vérifié avec cette clé publique comme secret, et vous la connaissez. Elle doit être identique à l'octet près, retour à la ligne final compris.

### Ce que la signature ne dit pas

Un jeton parfaitement signé reste valide même si le serveur oublie de poser **la bonne question**. Changez un identifiant dans l'adresse, pas dans le jeton : si `/api/users/2` répond avec le jeton de l'utilisateur 1, la faille est un défaut de contrôle d'accès, et c'est la plus fréquente.

## Erreurs fréquentes

- **Décoder avec `base64 -d`.** Les jetons utilisent un autre alphabet et pas de remplissage. La sortie est coupée ou refusée.
- **Oublier l'expiration.** Un jeton refusé est peut-être simplement trop vieux (`exp`).
- **Attaquer un secret RS256 au dictionnaire.** Il n'y en a pas.
- **Coller le jeton d'un client sur un site web.** C'est une session active. Décodez en local.

## Détection et atténuation

- Imposer l'algorithme dans le code, et ne jamais le lire dans le jeton.
- Utiliser un secret aléatoire d'au moins 32 octets, ou une paire de clés, et prévoir sa rotation.
- Vérifier `exp`, `iss` et `aud`, et garder des durées courtes. Prévoir la révocation.
- Ignorer `jku` et `x5u`, et chercher `kid` dans une liste fixe.
- Alerter sur les jetons avec `alg: none`, et sur les rafales de signatures invalides.

## Références

- [RFC 8725 : bonnes pratiques JWT](https://www.rfc-editor.org/rfc/rfc8725)
- [PortSwigger : attaques sur les JWT](https://portswigger.net/web-security/jwt)
- [jwt_tool](https://github.com/ticarpi/jwt_tool)
