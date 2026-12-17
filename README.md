# PyramidMail

Client mail Flutter (iOS, Android, Windows) basé sur `enough_mail` : connexion directe IMAP/SMTP à vos boîtes existantes.
Aucun serveur à vous, aucune clé API, aucun service payant. Les identifiants sont chiffrés localement (`flutter_secure_storage`).

## Lancer PyramidMail

Prérequis : [Flutter](https://docs.flutter.dev/get-started/install) (3.22 ou plus récent).

```bash
# 1. Créer le squelette de plateformes dans un dossier vide
flutter create --project-name pyramid_mail --org app.pyramid --platforms=android,ios,windows pyramid_mail
cd pyramid_mail

# 2. Remplacer pubspec.yaml et lib/, copier tool/ et README.md depuis cette archive

# 3. Appliquer les réglages (titre « PyramidMail », permission Internet Android, minSdk 23, iOS 13)
dart tool/patch_platforms.dart

# 4. Dépendances puis lancement
flutter pub get
flutter run -d windows      # Windows
flutter run -d android      # émulateur ou téléphone Android
flutter run -d ios          # Mac + Xcode requis
```

- **Windows** : installer Visual Studio 2022 avec la charge « Développement Desktop en C++ » **et** le composant « ATL » (requis par `flutter_secure_storage`).
- **iOS** : un Mac avec Xcode est indispensable pour compiler ; `cd ios && pod install` si besoin.
- **Android** : Android Studio / SDK installés (`flutter doctor`).

## Compiler avec Codemagic (Android, iOS, Windows)

1. Poussez le projet sur GitHub/GitLab/Bitbucket (idéalement après `flutter create` + `dart tool/patch_platforms.dart` pour versionner `android/`, `ios/`, `windows/`).
2. Sur codemagic.io : *Add application*, choisissez le dépôt. Le fichier `codemagic.yaml` à la racine est détecté et propose 3 workflows : `android`, `ios`, `windows`.
3. Lancez un build par workflow ; les artefacts (APK, `.zip` iOS, `.zip` Windows) se téléchargent en fin de build.

Limites à connaître :
- **Windows** : l'instance `windows_x2` n'est disponible que si la facturation est activée sur le compte Codemagic (pas dans l'offre gratuite).
- **iOS** : le build est volontairement non signé. Pour obtenir un IPA installable sur iPhone ou publier sur l'App Store, il faut un compte Apple Developer (99 USD/an) et la signature automatique Codemagic.
- **Android** : l'APK release est signé avec la clé de debug, donc installable à la main. Pour le Play Store, il faudra un keystore.

## Compiler avec GitHub Actions (alternative gratuite à Codemagic)

Le fichier `.github/workflows/build.yml` compile Android, iOS (non signé) et Windows à chaque push sur `main`, ou à la demande (onglet *Actions* > *Build PyramidMail* > *Run workflow*). Les fichiers produits sont dans les *Artifacts* de chaque exécution.

- Dépôt **public** : minutes gratuites sur les machines standard Linux, Windows et macOS.
- Dépôt **privé** : quota mensuel gratuit limité, et les minutes macOS et Windows comptent plus que les minutes Linux. Vérifiez le quota actuel sur la page de facturation GitHub.
- Les mêmes limites de signature qu'avec Codemagic s'appliquent : l'IPA iOS n'est pas installable sans compte Apple Developer.

## Mise en page
- Fenêtre < 900 px de large (téléphone) : liste simple, lecture en page plein écran, bouton flottant ✏️.
- Fenêtre ≥ 900 px (Windows, tablette) : deux colonnes, liste à gauche, lecture à droite.
- Mode sombre automatique (selon le système). Sous Windows, le bouton « Actualiser » remplace le pull-to-refresh.

## Où créer un mot de passe d'application

| Fournisseur | Où | Remarques |
|---|---|---|
| **Gmail** | myaccount.google.com/apppasswords | Validation en 2 étapes obligatoire. Comptes Workspace : l'admin peut bloquer. |
| **iCloud** | account.apple.com > Connexion et sécurité > Mots de passe d'app | Authentification à deux facteurs requise. Identifiant = adresse iCloud complète. |
| **Yahoo** | login.yahoo.com/account/security > Générer un mot de passe d'application | |
| **GMX** | Paramètres > Messagerie > POP3/IMAP : activer l'accès | Avec la double authentification : mot de passe d'application dans « Sécurité ». |
| **Outlook / Hotmail** | account.live.com/proofs/manage | Microsoft impose de plus en plus OAuth2 : la connexion par mot de passe peut être refusée. |
| **Infomaniak** | Manager > Mail > votre adresse > Mots de passe d'appareil | Serveur `mail.infomaniak.com` (993 SSL / 465 SSL). |
| **Proton Mail** | Non disponible directement | IMAP/SMTP uniquement via **Proton Mail Bridge** (offre payante, application de bureau). Utilisable sous Windows avec « Autre fournisseur » : `127.0.0.1`, IMAP 1143 STARTTLS, SMTP 1025 STARTTLS, identifiants fournis par Bridge. Le certificat local auto-signé de Bridge peut faire échouer le test TLS en v1. Pas de Bridge sur iOS/Android. |

### Autres fournisseurs (mode « Autre fournisseur », comme « Autre » dans Apple Mail ou Samsung Mail)
Saisissez l'adresse : PyramidMail essaie d'abord l'autodétection. Sinon, renseignez à la main (valeurs courantes, à vérifier chez votre fournisseur) :

| Fournisseur | IMAP | SMTP | Mot de passe |
|---|---|---|---|
| Zoho | imap.zoho.com 993 SSL | smtp.zoho.com 465 SSL | Zoho > Sécurité > Mots de passe d'application |
| Fastmail | imap.fastmail.com 993 SSL | smtp.fastmail.com 465 SSL | Réglages > Confidentialité et sécurité > Intégrations |
| AOL | imap.aol.com 993 SSL | smtp.aol.com 465 SSL | login.aol.com/account/security |
| mailbox.org | imap.mailbox.org 993 SSL | smtp.mailbox.org 465 SSL | Réglages > Sécurité > Mots de passe d'application |
| OVH (MX Plan) | ssl0.ovh.net 993 SSL | ssl0.ovh.net 465 SSL | Mot de passe de l'adresse |
| IONOS | imap.ionos.fr 993 SSL | smtp.ionos.fr 465 SSL | Mot de passe de l'adresse |
| Orange | imap.orange.fr 993 SSL | smtp.orange.fr 465 SSL | Mot de passe de messagerie |
| Free | imap.free.fr 993 SSL | smtp.free.fr 465 SSL | Mot de passe de messagerie |

Mode « SSL/TLS » = connexion chiffrée directe (ports 993 / 465). « STARTTLS » = ports 143 / 587.

## Tâches partagées avec Notes et Agenda
« Créer une tâche » enregistre dans `shared_preferences` sous la clé `pyramid.tasks.v1` une liste JSON :

```json
{ "id": "…", "title": "…", "notes": "…", "createdAt": "ISO-8601", "dueDate": "ISO-8601|null", "done": false,
  "source": { "app": "pyramidmail", "account": "…", "mailbox": "INBOX", "uid": 123, "messageId": "<…>", "subject": "…", "from": "…" } }
```
Pour que vos futures apps la lisent, regroupez le modèle `TaskItem` et `TaskStore` dans un package Dart commun (même stockage ou fichier JSON partagé).

## Structure
```
lib/main.dart            point d'entrée, thème, routage racine
lib/providers.dart       préréglages des fournisseurs
lib/mail_service.dart    IMAP/SMTP, autodétection, erreurs lisibles
lib/app_state.dart       comptes (stockage sécurisé)
lib/task_store.dart      tâches locales
lib/screens/             fournisseurs, connexion, boîte de réception, lecteur, rédaction, tâches
```

## Limites de la v1
Pas de pièces jointes, pas de suppression/archivage, pas de notifications push ni de recherche. Les en-têtes se chargent par lots de 30 (bouton « Charger plus »).
