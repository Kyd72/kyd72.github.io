---
lang: fr
title: Projets
permalink: /projects/
icon: fas fa-terminal
order: 1
---

## tmd5-0 : un orchestrateur de pentest où le modèle ne voit jamais vos données

**tmd5-0** permet à un modèle d'IA (Claude Desktop, une API ou un LLM local) de piloter de vrais outils de pentest, sans jamais lui confier quoi que ce soit de sensible.

La plupart des agents de pentest par IA envoient les adresses IP, les noms d'hôtes et les identifiants de la cible directement dans le contexte du modèle. Les données du client quittent alors la mission et se retrouvent dans les journaux d'un fournisseur et dans l'historique de la conversation. tmd5-0 repose sur la règle inverse :

> **Le modèle ne voit jamais une valeur réelle.** Il ne manipule que des jetons comme `IP_0001`, `HOST_0007` ou `CRED_0001`. Les vraies valeurs n'existent que sur l'orchestrateur, dans un coffre chiffré.
{: .prompt-tip }

### Comment ça marche

```text
   OPÉRATEUR                  ORCHESTRATEUR                   ATTAQUANT
   (le modèle + vous)         (détient les secrets)           (outils Kali, sans shell)
  +----------------+        +-----------------------+       +---------------------+
  | le modèle voit |  MCP   | détokenise            |  SSH  | le runner revérifie |
  | des JETONS     | -----> | vérifie le périmètre  | ----> | la commande avec sa |
  | ex. HOST_0001  |        | construit la VRAIE    |       | propre liste blanche| --> cible
  |                | <----- | commande, retokenise  | <---- | puis l'exécute      |
  +----------------+        +-----------------------+       +---------------------+
    ZONE NON FIABLE           FRONTIÈRE 1 (code)              FRONTIÈRE 2 (code)

  Canal séparé, réservé à l'humain : une console opérateur sur 127.0.0.1
  affiche la vraie commande et les vraies valeurs, pour approuver ou refuser.
```

1. **Le modèle propose.** Il appelle un outil typé via MCP, avec des jetons.
2. **Le code décide.** L'orchestrateur résout le jeton en cible réelle, la met sous forme canonique, la compare au périmètre de la mission et construit la commande.
3. **Une seconde frontière revérifie.** Sur la machine d'attaque, le runner valide la commande avec sa propre liste blanche, indépendante, et l'exécute sans shell.
4. **La sortie est filtrée avant de revenir.** Chaque outil déclare les champs qui peuvent retourner au modèle, les valeurs sont de nouveau remplacées par des jetons, et un dernier contrôle bloque toute la réponse si une seule valeur réelle y figure.
5. **Vous gardez la main.** Les actions sensibles attendent votre approbation dans la console opérateur, où vous voyez la vraie commande.

### Règles de conception

- **La sécurité est du code déterministe, pas un prompt.** Une protection qui ne tient que parce que le modèle se comporte bien n'est pas une protection. Chaque contrôle se teste sans LLM.
- **Refus par défaut.** Au moindre doute (une exception, une configuration absente, un cas imprévu), la réponse est non.
- **Pas de shell sur la machine d'attaque.** Les commandes sont passées sous forme de listes d'arguments, jamais de chaînes qu'un shell interpréterait.
- **La machine la plus exposée est celle qui en sait le moins.** La machine d'attaque ne détient qu'une empreinte de la mission, ni le périmètre ni les secrets.

### État actuel

- 80 outils exposés au modèle via MCP, tous tokenisés : reconnaissance, web, DNS, TLS, JWT, Active Directory, OSINT et exploitation supervisée.
- Une console opérateur avec un écran d'approbation, un arrêt d'urgence et un graphe de l'attaque.
- Environ 2 000 tests automatisés, avec 100 % de couverture de branches exigée sur les modules de sécurité.
- Écrit en Python, sous licence Apache 2.0.

### Limites assumées

- Le contrôle de sortie protège ce qui revient vers le modèle. Ce n'est pas un filtre du trafic sortant de la machine d'attaque : ce rôle revient à un pare-feu.
- L'épinglage d'IP contre le DNS rebinding est fait pour certains outils et reste à étendre aux autres.
- Les implants de commande et contrôle, la persistance, l'exfiltration de masse et l'évasion d'EDR sont hors périmètre par conception.

### Statut

Le dépôt est privé le temps que je termine sa validation sur un vrai lab. Une publication est en préparation. Lire l'article de conception : [Le modèle ne voit jamais vos données](/posts/tmd5-0-the-model-never-sees-your-data/).
