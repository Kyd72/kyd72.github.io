---
lang: fr
title: Outils & PoC
permalink: /tools/
icon: fas fa-screwdriver-wrench
order: 3
---

Des outils sur mesure et des exploits de démonstration que je développe pour des missions autorisées, chacun avec sa page ici et son code [sur GitHub](https://github.com/Kyd72).

> Cette section est en préparation. Rien n'est encore publié : les outils et les PoC ci-dessous apparaîtront au fur et à mesure.
{: .prompt-info }

## Outils

De petits utilitaires ciblés, pensés pour s'installer en une commande et laisser le moins de traces possible : ils s'appuient sur des binaires légitimes du système (LOLBAS) et évitent d'écrire des fichiers, car l'OPSEC compte sur une vraie mission. Chaque page explique ce que fait l'outil, comment l'installer, comment l'utiliser, et comment un défenseur peut le détecter et l'arrêter.

{% include tools-list.html type="tool" %}

## PoC

Des exploits de démonstration pour des CVE publiées, pour comprendre une vulnérabilité et vérifier si un système est exposé. Chaque page nomme le produit et les versions concernés, renvoie à l'avis de l'éditeur et donne le correctif ou la mesure d'atténuation.

{% include tools-list.html type="poc" %}

## Règles

- **Usage autorisé uniquement.** Tout ici sert à des tests de sécurité que vous avez le droit de mener et à la formation. Aucun outil ni PoC ne vise un tiers précis.
- **Vulnérabilités publiées uniquement.** Un PoC n'est écrit que pour une CVE déjà publique et corrigée (ou coordonnée avec l'éditeur), jamais pour une faille non divulguée.
- **La détection accompagne l'évasion.** Chaque technique d'OPSEC est présentée avec sa détection et son atténuation, pour que la page serve aussi aux défenseurs.
- **Le blog présente, GitHub héberge.** Le code vit dans son dépôt ; la page ici explique la conception, l'installation et l'usage.
