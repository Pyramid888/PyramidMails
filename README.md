# StrasseMails

StrasseMails is a cross-platform email client for Android, iOS and Windows. It brings multiple email accounts together in one interface, so you can read and send messages without switching between provider apps.

Your mailbox remains hosted by your email provider. StrasseMails connects directly to the provider's mail servers; it does not operate a central server that stores your mailbox.

## Features

- Manage multiple email accounts in one application.
- Read messages from your mail folders and refresh the mailbox.
- Compose and reply to emails.
- Create local tasks from messages.
- Use a responsive interface adapted to phones and wider screens.
- Store account credentials and OAuth refresh tokens in the device's secure storage.
- Connect to mail servers using encrypted SSL/TLS or STARTTLS connections.
- Block remote images and active content in HTML emails by default to reduce tracking and exposure to unsafe content.

## Downloads

The GitHub Actions workflow produces platform-specific build artifacts:

- **Android:** `StrasseMails-Android.apk`
- **Windows:** `StrasseMails-Windows-Setup.exe`
- **iOS:** `StrasseMails-iOS.ipa`

Open the repository's **Actions** tab, select the latest successful build, and download the artifact for your platform. The iOS package is an unsigned build artifact and may require signing before it can be installed.

### Windows installation

Download and run `StrasseMails-Windows-Setup.exe`. The installer places the application and its required runtime files in Program Files and creates a Start menu shortcut. You can uninstall the application from **Windows Settings > Apps > Installed apps**.

Do not run the standalone `strasse_mail.exe` from the build directory by itself: it requires the accompanying runtime files and data directory.

## Getting started

1. Install and open StrasseMails.
2. Choose your email provider.
3. Enter the email address and follow the authentication steps shown in the app.
4. Complete any provider-specific sign-in or authorization page.

Some providers require an app-specific password instead of the regular account password. Follow the provider's instructions when the app displays this requirement.

### Gmail

Choose **Gmail** and use **Continue with Google**. StrasseMails uses OAuth 2.0 and XOAUTH2 for IMAP and SMTP access. On Windows, authentication is completed in the default browser and returned to the application.

### Outlook.com and Microsoft 365

Choose the Microsoft/Outlook sign-in option and complete Microsoft's device-code authentication flow in your browser. StrasseMails uses OAuth 2.0 for supported Outlook mail access. If an account was previously connected with an incompatible authorization, remove that account from StrasseMails and connect it again.

### Other providers

StrasseMails includes preset connection settings for a range of providers, including:

- iCloud Mail
- Yahoo Mail
- GMX
- Infomaniak
- Orange and Wanadoo
- SFR and Neuf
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

Provider authentication requirements can change. Some services require OAuth authorization or an app-specific password, and the availability of a connection depends on the provider's current policies and account settings.

For providers not listed, choose **Other provider** and enter the IMAP and SMTP server details supplied by your email provider. Automatic server discovery may be available for some domains.

### Proton Mail

Direct IMAP access requires Proton Mail Bridge. Bridge is generally intended to run on a computer and is not a direct mobile sign-in method.

## Privacy and security

- Account credentials and OAuth refresh tokens are stored using the platform's secure storage facility.
- Mail server connections use SSL/TLS or STARTTLS where supported.
- Remote images and active HTML email content are blocked by default.
- Mailboxes remain with their respective providers; StrasseMails does not provide a central mailbox-hosting service.
- Local tasks are stored on the device.

See [PRIVACY.md](PRIVACY.md) for more information.

## Current limitations

Some features are not yet available, including attachment handling, full-text message search, deleting or archiving messages from within the app, and new-message notifications.

Compatibility also depends on each email provider's authentication rules and server configuration.

## License

StrasseMails is distributed under the **GNU General Public License v3.0**. See [LICENSE](LICENSE) for the full license text.

Copyright (C) 2026 Pyramid888.
