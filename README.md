# StrasseMails

StrasseMail est une application de messagerie pour iPhone, Android et Windows. Elle permet de consulter et d’envoyer des e-mails depuis plusieurs comptes dans une seule interface.

Les messages restent hébergés chez votre fournisseur. StrasseMail se connecte directement aux serveurs de messagerie et enregistre les identifiants dans le stockage sécurisé de l’appareil.

## Installation sur Windows

Téléchargez **StrasseMail-Setup.exe** depuis l’artefact **StrasseMail-Windows-Installer** du dernier workflow GitHub Actions, puis lancez-le. L’installateur copie l’application et toutes ses bibliothèques nécessaires dans Program Files, crée un raccourci dans le menu Démarrer et propose aussi un raccourci sur le Bureau.

Après l’installation, ouvrez StrasseMail depuis le menu Démarrer ou son raccourci. Il n’est plus nécessaire de lancer le fichier téléchargé. Pour supprimer l’application, utilisez **Paramètres Windows > Applications > Applications installées**.

Le fichier `strasse_mail.exe` du dossier de compilation n’est pas autonome : il doit rester avec les DLL et le dossier `data` fournis dans l’archive Windows complète.


## Première connexion

1. Ouvrez StrasseMail.
2. Choisissez votre fournisseur.
3. Saisissez votre adresse e-mail et le mot de passe demandé par ce fournisseur.
4. Appuyez sur **Se connecter**.

Pour certains services, le mot de passe habituel ne fonctionne pas : il faut créer un mot de passe d’application depuis les paramètres du compte. Le lien d’aide correspondant est affiché pendant la connexion.

**Gmail :** choisissez **Gmail**, puis appuyez sur **Continuer avec Google** sur Android, iOS ou Windows. StrasseMails utilise OAuth 2.0 et XOAUTH2 pour la réception IMAP et l’envoi SMTP. Sur Windows, la connexion ouvre le navigateur par défaut, revient dans l’application via une adresse locale temporaire et conserve un jeton de renouvellement dans le stockage sécurisé.

Les identifiants OAuth Android, iOS et Windows fournis sont intégrés dans le code. Dans Google Cloud Console, le client Android doit être associé au package `com.pyramid.mails` et à la SHA-1 du certificat de l’APK. Le client iOS doit utiliser l’identifiant d’application `com.pyramid.mails`, et le client Windows doit être de type **Application de bureau**. Activez le scope Gmail `https://mail.google.com/` sur l’écran de consentement et ajoutez les comptes de test tant que l’application est en mode test.

**Configuration Android :** le client OAuth de type **Application Web** fourni est intégré dans le code et transmis comme `serverClientId` à Google Sign-In. Le client Android natif reste associé au package `com.pyramid.mails` et à la SHA-1 du certificat de l’APK. Le client iOS utilise le bundle ID `com.pyramid.mails`. Le client Windows utilise le flux de bureau avec PKCE. Google demande également le `client_secret` pour l’échange du code et le renouvellement du jeton sur ce client. Ajoutez-le dans **Settings > Secrets and variables > Actions > New repository secret**, avec le nom `GOOGLE_WINDOWS_CLIENT_SECRET`. Le workflow le transmet à la compilation Windows ; ne le placez pas directement dans le dépôt.

## Fournisseurs disponibles

Les réglages sont préremplis pour :

- Gmail
- iCloud Mail
- Yahoo Mail
- GMX
- Infomaniak
- Orange et Wanadoo
- SFR et Neuf
- Free
- La Poste
- Zoho Mail
- Fastmail
- AOL Mail
- OVHcloud
- IONOS
- Bouygues Telecom (Bbox)
- Gandi Mail
- mailbox.org
- Mail.com

Pour un autre service, choisissez **Autre fournisseur**. StrasseMail essaiera de trouver les paramètres automatiquement. Vous pourrez aussi saisir les serveurs IMAP et SMTP fournis par votre opérateur.

**Outlook.com et Microsoft 365 :** Microsoft exige une connexion OAuth2 pour ces comptes. Cette authentification n’est pas encore intégrée à StrasseMail ; la connexion avec le mot de passe seul ne fonctionnera pas.

**Proton Mail :** l’accès IMAP nécessite Proton Mail Bridge. Cette configuration n’est pas adaptée à une utilisation directe sur iPhone ou Android.

## Utilisation

La boîte de réception permet de consulter les messages récents, d’actualiser les dossiers et de charger davantage de messages.

Le menu latéral donne accès aux comptes enregistrés et aux dossiers du serveur : réception, envoyés, brouillons, archives, courrier indésirable et corbeille.

Vous pouvez rédiger un message, répondre à un e-mail et créer une tâche à partir d’un message. Les tâches sont conservées sur l’appareil.

Sur téléphone, les messages s’ouvrent sur une page dédiée. Sur les fenêtres larges, la liste et le lecteur sont affichés côte à côte.

## Confidentialité

- Les identifiants sont enregistrés dans le stockage sécurisé du système.
- Les connexions aux serveurs de messagerie utilisent SSL/TLS ou STARTTLS.
- Les images distantes et les contenus actifs des e-mails HTML sont bloqués pour limiter le suivi et les contenus dangereux à l’ouverture.
- Les liens présents dans les messages s’ouvrent dans le navigateur ou l’application correspondante.
- StrasseMail ne dispose pas d’un serveur central qui stocke les boîtes aux lettres.

## Limites actuelles

Les pièces jointes, la recherche dans les messages, la suppression et l’archivage depuis l’application, ainsi que les notifications de nouveaux messages ne sont pas encore disponibles.

La disponibilité de la connexion dépend aussi des réglages de sécurité de chaque fournisseur. Certains comptes exigent un mot de passe d’application ou une méthode d’authentification spécifique.



Copyright (c) Pyramid888. All rights reserved.
