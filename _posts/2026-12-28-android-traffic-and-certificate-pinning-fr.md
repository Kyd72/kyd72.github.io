---
lang: fr
title: "Android : trafic et épinglage de certificat"
permalink: /posts/android-traffic-and-certificate-pinning/
date: 2026-12-28 11:10:00 +0100
categories: [Mobile Security, Android]
tags: [mobile, android, network, tls, pinning]
description: "Trois raisons différentes pour lesquelles le proxy reste vide. Trouver laquelle avant d'essayer un contournement."
---

## Quand l'utiliser

Pour voir les échanges entre l'application et [son API](/posts/the-api-behind-a-mobile-app/), ou quand l'application affiche « pas de connexion » dès qu'un proxy est présent.

## Commandes rapides

Envoyez le trafic vers un proxy ouvert sur le port 8080 de l'ordinateur. La dernière ligne retire le réglage :

```bash
adb reverse tcp:8080 tcp:8080
adb shell settings put global http_proxy 127.0.0.1:8080
adb shell settings put global http_proxy :0
```

Ajoutez le certificat du proxy à ceux du système, sur un émulateur sans Play Store :

```bash
openssl x509 -inform DER -in burp.der -out burp.pem
HASH=$(openssl x509 -subject_hash_old -noout -in burp.pem)
cp burp.pem $HASH.0
adb root && adb remount
adb push $HASH.0 /system/etc/security/cacerts/
adb shell chmod 644 /system/etc/security/cacerts/$HASH.0
```

Sur Android 14 et plus, cela ne suffit plus : les certificats utilisés sont dans `/apex/com.android.conscrypt/cacerts`. Le plus simple est un émulateur avec une version antérieure.

## Comment ça marche

Ouvrez d'abord un site dans le navigateur du téléphone. S'il apparaît dans le proxy, l'installation est bonne et le problème vient de l'application. Ensuite :

| Symptôme | Cause | Solution |
|---|---|---|
| rien du tout dans le proxy | l'application ignore le proxy du système | rediriger le trafic |
| connexion ouverte puis fermée, erreur de certificat | elle n'accepte pas votre autorité | certificat système |
| pareil, avec le certificat système installé | **épinglage** | modifier le contrôle |

### L'application n'accepte pas votre autorité

Depuis la version cible 24, les applications ignorent les certificats ajoutés par l'utilisateur. Ce n'est pas de l'épinglage, seulement la règle par défaut.

### L'épinglage

L'application connaît le certificat ou la clé attendus, et refuse tout autre. Voyez où c'est fait :

```bash
grep -rnE 'CertificatePinner|checkServerTrusted|X509TrustManager|HostnameVerifier|sha256/' src/sources
cat decoded/res/xml/network_security_config.xml
```

Puis, du plus général au plus précis :

```bash
objection -n com.example.app -s start --startup-command 'android sslpinning disable'
```

```javascript
Java.perform(() => {
  const Pinner = Java.use('okhttp3.CertificatePinner');
  Pinner.check.overload('java.lang.String', 'java.util.List').implementation = function (host, certs) {
    console.log('pinning skipped for', host);
  };
});
```

Si l'épinglage est déclaré seulement dans `network_security_config.xml`, on peut aussi le retirer en modifiant le fichier et en signant l'APK à nouveau. Le mieux reste de demander au client une **version de test sans épinglage** : cela fait gagner une journée, et le rapport n'est pas moins bon.

### Flutter

Flutter ne suit ni le proxy du système ni le fichier de configuration réseau. Les scripts généraux n'ont aucun effet dessus : il faut une redirection et un script propre à sa bibliothèque.

## Erreurs fréquentes

- **Confondre les deux dernières lignes du tableau.** Essayer des scripts d'épinglage alors qu'il manque un certificat système.
- **Oublier de retirer le proxy.** Le téléphone n'a alors plus internet.
- **Rapporter l'absence d'épinglage comme une faille grave.** C'est une protection supplémentaire. Accepter **n'importe quel** certificat, en revanche, est grave.
- **Ne lire que le HTTP.** Cherchez d'autres échanges avec une capture réseau : WebSocket, MQTT, ou une bibliothèque qui envoie des statistiques.

## Détection et atténuation

- Ne jamais écrire un `checkServerTrusted` ou un `HostnameVerifier` qui accepte tout, même « pour les tests ». Utiliser cette section, active seulement en débogage :

```xml
<network-security-config>
  <debug-overrides>
    <trust-anchors>
      <certificates src="user" />
    </trust-anchors>
  </debug-overrides>
</network-security-config>
```

- Si vous épinglez, épinglez la **clé publique**, avec une clé de secours, et prévoyez le renouvellement. Une erreur coupe tous les utilisateurs jusqu'à la prochaine mise à jour.
- Ne pas compter sur l'épinglage pour cacher l'API. Elle sera lue.
- Côté serveur, surveiller les versions inconnues de l'application et les clients modifiés.

## Références

- [Android : configuration de sécurité réseau](https://developer.android.com/privacy-and-security/security-config)
- [OWASP : Certificate and Public Key Pinning](https://community.owasp.org/controls/Certificate_and_Public_Key_Pinning)
- [CWE-295 : Improper Certificate Validation](https://cwe.mitre.org/data/definitions/295.html)
