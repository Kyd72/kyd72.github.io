---
lang: fr
title: "tmd5-0 : le modèle ne voit jamais vos données"
permalink: /posts/tmd5-0-the-model-never-sees-your-data/
date: 2026-12-19 09:00:00 +0100
categories: [tmd5-0, Conception]
tags: [ia, pentest, mcp, confidentialité, sécurité-des-llm]
description: Pourquoi j'ai construit un orchestrateur de pentest où le modèle d'IA pilote les outils mais ne voit que des jetons, jamais les vraies adresses IP, les noms d'hôtes ni les identifiants.
pin: true
---

Les modèles d'IA deviennent bons pour piloter des outils de pentest. Donnez-leur un shell et une cible : ils lancent `nmap`, lisent la sortie et choisissent l'étape suivante. Le problème tient à tout ce que cette phrase passe sous silence.

Quand un modèle lance directement vos outils, trois choses se produisent :

1. **Les données de votre client quittent la mission.** Chaque adresse IP, chaque nom d'hôte et chaque empreinte de mot de passe présents dans la sortie d'un outil entrent dans le contexte du modèle. Ils partent donc chez un fournisseur et restent dans un historique de conversation.
2. **Le modèle devient une frontière de sécurité.** S'il décide de ce qui est dans le périmètre, une hallucination ou une mauvaise déduction peut envoyer du trafic vers un système que vous n'étiez pas autorisé à tester.
3. **La cible peut parler à votre agent.** Une bannière, une page web ou un nom de fichier remonté par un scan peut contenir des instructions. C'est une injection de prompt, et le modèle n'a aucun moyen fiable de distinguer une donnée d'un ordre.

Je ne voulais pas régler cela avec un prompt système plus long. Une règle qui ne tient que si le modèle se comporte bien n'est pas un contrôle. J'ai donc construit **tmd5-0** autour d'une décision : le modèle propose, et du code déterministe vérifie et exécute.

## Des jetons à la place des valeurs

Le fichier de mission contient les données sensibles : périmètre, domaines, identifiants. Le modèle n'en reçoit aucune. Il reçoit des jetons :

| Ce que voit le modèle | Ce que cela désigne |
| --- | --- |
| `IP_0001` | une vraie adresse IP du périmètre |
| `HOST_0007` | un vrai nom d'hôte |
| `CRED_0001` | un nom d'utilisateur et son secret |

Quand le modèle demande à scanner `HOST_0007`, l'orchestrateur résout le jeton, compare la cible réelle au périmètre et construit la vraie commande. Quand l'outil répond, l'orchestrateur remplace chaque valeur réelle par un jeton avant que quoi que ce soit ne revienne au modèle.

Le modèle peut toujours raisonner. Il sait que `HOST_0007` expose SMB et que `CRED_0001` y fonctionne. Il ne peut simplement pas divulguer ce qu'il n'a jamais eu.

## Trois couches sur le chemin du retour

Remplacer des valeurs dans du texte est fragile, et tmd5-0 ne s'y fie donc pas seul.

- **Des vues par liste blanche.** Chaque outil déclare les champs de sa sortie qui peuvent retourner au modèle. La question posée est « qu'envoie-t-on », pas « que retire-t-on ». Si un parseur échoue, le modèle reçoit une vue vide, jamais une sortie d'erreur brute.
- **La tokenisation.** Dans les champs autorisés, les valeurs réelles sont remplacées par des jetons.
- **Le contrôle de sortie.** En dernier filet, la réponse est comparée à toutes les valeurs réelles connues de l'orchestrateur. Une seule correspondance bloque la réponse entière.

## Deux frontières faites de code

L'orchestrateur construit la commande à partir de la forme canonique de la cible. `10.10.10.5`, son écriture octale, son écriture hexadécimale et sa forme IPv6 désignent la même machine. Elles sont donc ramenées à une seule forme, ou refusées, avant le contrôle du périmètre. Sans cela, changer de notation suffirait à contourner une liste blanche.

La machine d'attaque fait ensuite tourner un runner minimal qui n'expose aucun shell. Il reçoit une liste d'arguments déjà construite, la contrôle de nouveau avec sa propre liste blanche de binaires et d'options, puis l'exécute telle quelle. Un `; rm -rf /` glissé dans un argument n'est qu'une chaîne inoffensive transmise à l'outil.

## L'humain voit ce que le modèle ne voit pas

Les vraies commandes et les vraies valeurs doivent tout de même être visibles par quelqu'un : l'opérateur. Une console liée à `127.0.0.1` affiche la commande réelle de chaque action sensible (exécution de code à distance, extraction d'identifiants, écritures dans Active Directory) et attend une approbation. Ce canal est séparé de celui du modèle, et rien n'en est jamais relayé au modèle.

## Ce que cela ne résout pas

Je préfère énoncer les limites plutôt que de vous laisser les découvrir.

- Le contrôle de sortie filtre ce qui revient vers le modèle. Il ne contrôle pas ce que la machine d'attaque envoie sur le réseau. C'est le travail d'un pare-feu.
- L'épinglage d'IP contre le DNS rebinding couvre aujourd'hui certains outils, pas tous.
- La chaîne complète demande encore de la validation sur un vrai lab avant que je la dise prête pour la production.

## La suite

Le dépôt est privé le temps de terminer cette validation, et une publication est en préparation. Dans les prochains articles, je détaillerai les garde-fous, et j'expliquerai pourquoi je garde le moteur séparé des playbooks qui lui disent comment tester.

Si vous travaillez sur des agents IA pour la sécurité et souhaitez échanger, vous me trouverez sur [GitHub](https://github.com/Kyd72) ou sur [LinkedIn](https://www.linkedin.com/in/franckyaccro/).
