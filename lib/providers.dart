import 'package:flutter/material.dart';

class MailProvider {
  const MailProvider({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    required this.passwordHelp,
    this.imapHost = '',
    this.imapPort = 993,
    this.imapSsl = true,
    this.smtpHost = '',
    this.smtpPort = 465,
    this.smtpSsl = true,
    this.passwordUrl,
    this.domains = const [],
    this.requiresOAuth = false,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final String passwordHelp;
  final String? passwordUrl;
  final String imapHost;
  final int imapPort;
  final bool imapSsl;
  final String smtpHost;
  final int smtpPort;
  final bool smtpSsl;
  final List<String> domains;
  final bool requiresOAuth;

  bool get isManual => id == 'other';
}

const List<MailProvider> kProviders = [
  MailProvider(
    id: 'gmail',
    name: 'Gmail',
    icon: Icons.mail_rounded,
    color: Color(0xFFEA4335),
    imapHost: 'imap.gmail.com',
    smtpHost: 'smtp.gmail.com',
    domains: ['gmail.com', 'googlemail.com'],
    passwordUrl: 'https://myaccount.google.com/apppasswords',
    passwordHelp: 'Google recommande une connexion « Se connecter avec Google » (OAuth2), qui n’est pas encore intégrée à PyramidMail. En attendant, vous pouvez essayer un mot de passe d’application après avoir activé la validation en deux étapes. Google peut toutefois refuser cette méthode selon le compte ou ses règles de sécurité.',
  ),
  MailProvider(
    id: 'icloud',
    name: 'iCloud Mail',
    icon: Icons.cloud_rounded,
    color: Color(0xFF3E91FF),
    imapHost: 'imap.mail.me.com',
    smtpHost: 'smtp.mail.me.com',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['icloud.com', 'me.com', 'mac.com'],
    passwordUrl: 'https://account.apple.com/account/manage',
    passwordHelp: 'Créez un mot de passe spécifique à l’application dans votre compte Apple. Utilisez votre adresse iCloud complète comme identifiant.',
  ),
  MailProvider(
    id: 'yahoo',
    name: 'Yahoo Mail',
    icon: Icons.alternate_email_rounded,
    color: Color(0xFF6001D2),
    imapHost: 'imap.mail.yahoo.com',
    smtpHost: 'smtp.mail.yahoo.com',
    domains: ['yahoo.com', 'yahoo.fr', 'ymail.com', 'rocketmail.com'],
    passwordUrl: 'https://login.yahoo.com/account/security',
    passwordHelp: 'Dans la sécurité du compte Yahoo, générez un mot de passe d’application et utilisez-le ici.',
  ),
  MailProvider(
    id: 'gmx',
    name: 'GMX',
    icon: Icons.mark_email_read_rounded,
    color: Color(0xFF1C449B),
    imapHost: 'imap.gmx.net',
    smtpHost: 'mail.gmx.net',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['gmx.com', 'gmx.fr', 'gmx.net', 'gmx.de', 'gmx.at', 'gmx.ch'],
    passwordUrl: 'https://www.gmx.com/mail/',
    passwordHelp: 'Vérifiez que l’accès IMAP est activé dans les paramètres GMX. Si la double authentification est active, créez un mot de passe d’application.',
  ),
  MailProvider(
    id: 'outlook',
    name: 'Outlook / Hotmail',
    icon: Icons.mail_outline_rounded,
    color: Color(0xFF0078D4),
    imapHost: 'outlook.office365.com',
    smtpHost: 'smtp-mail.outlook.com',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['outlook.com', 'outlook.fr', 'hotmail.com', 'hotmail.fr', 'live.com', 'live.fr', 'msn.com'],
    passwordUrl: 'https://support.microsoft.com/fr-fr/outlook/pop-imap-and-smtp-settings-for-outlook-com',
    passwordHelp: 'Microsoft impose OAuth2 / Authentification moderne pour Outlook.com et Microsoft 365. La connexion par mot de passe n’est pas prise en charge dans cette version.',
    requiresOAuth: true,
  ),
  MailProvider(
    id: 'infomaniak',
    name: 'Infomaniak',
    icon: Icons.shield_rounded,
    color: Color(0xFF0098FF),
    imapHost: 'mail.infomaniak.com',
    smtpHost: 'mail.infomaniak.com',
    domains: ['ik.me', 'ikmail.com', 'infomaniak.ch'],
    passwordUrl: 'https://manager.infomaniak.com',
    passwordHelp: 'Dans le Manager Infomaniak, ouvrez votre adresse e-mail et créez un mot de passe d’appareil.',
  ),
  MailProvider(
    id: 'orange',
    name: 'Orange / Wanadoo',
    icon: Icons.wifi_rounded,
    color: Color(0xFFFF7900),
    imapHost: 'imap.orange.fr',
    smtpHost: 'smtp.orange.fr',
    domains: ['orange.fr', 'wanadoo.fr'],
    passwordHelp: 'Utilisez le mot de passe de votre boîte mail Orange. Vérifiez que l’accès depuis un logiciel de messagerie est autorisé.',
  ),
  MailProvider(
    id: 'sfr',
    name: 'SFR / Neuf',
    icon: Icons.signal_cellular_alt_rounded,
    color: Color(0xFFE4002B),
    imapHost: 'imap.sfr.fr',
    smtpHost: 'smtp.sfr.fr',
    domains: ['sfr.fr', 'neuf.fr', 'cegetel.net', '9online.fr', 'numericable.fr'],
    passwordHelp: 'Utilisez le mot de passe de votre boîte mail SFR. Les serveurs sécurisés utilisent SSL/TLS.',
  ),
  MailProvider(
    id: 'free',
    name: 'Free',
    icon: Icons.public_rounded,
    color: Color(0xFFCD0000),
    imapHost: 'imap.free.fr',
    smtpHost: 'smtp.free.fr',
    domains: ['free.fr'],
    passwordHelp: 'Utilisez l’adresse Free complète et son mot de passe. L’accès IMAP et l’authentification SMTP doivent être activés.',
  ),
  MailProvider(
    id: 'laposte',
    name: 'La Poste',
    icon: Icons.mark_email_unread_rounded,
    color: Color(0xFFFFCC00),
    imapHost: 'imap.laposte.net',
    smtpHost: 'smtp.laposte.net',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['laposte.net'],
    passwordHelp: 'Utilisez les identifiants de votre boîte La Poste. Le serveur IMAP utilise SSL/TLS et le serveur SMTP le port 587.',
  ),
  MailProvider(
    id: 'zoho',
    name: 'Zoho Mail',
    icon: Icons.business_rounded,
    color: Color(0xFFEF4B4C),
    imapHost: 'imap.zoho.com',
    smtpHost: 'smtp.zoho.com',
    domains: ['zoho.com', 'zohomail.com'],
    passwordUrl: 'https://www.zoho.com/fr/mail/help/imap-access.html',
    passwordHelp: 'Activez l’accès IMAP dans les paramètres Zoho. Si la double authentification est activée, créez un mot de passe spécifique à l’application.',
  ),
  MailProvider(
    id: 'zoho-eu',
    name: 'Zoho Mail Europe',
    icon: Icons.business_rounded,
    color: Color(0xFFEF4B4C),
    imapHost: 'imap.zoho.eu',
    smtpHost: 'smtp.zoho.eu',
    domains: ['zoho.eu', 'zohomail.eu'],
    passwordUrl: 'https://www.zoho.com/fr/mail/help/imap-access.html',
    passwordHelp: 'Activez l’accès IMAP dans les paramètres Zoho. Les comptes hébergés dans le centre de données européen utilisent les serveurs .eu.',
  ),
  MailProvider(
    id: 'fastmail',
    name: 'Fastmail',
    icon: Icons.bolt_rounded,
    color: Color(0xFF4A68D8),
    imapHost: 'imap.fastmail.com',
    smtpHost: 'smtp.fastmail.com',
    domains: ['fastmail.com', 'fastmail.fm'],
    passwordHelp: 'Créez un mot de passe d’application dans les paramètres Fastmail. Le mot de passe principal du compte n’est pas accepté pour les connexions IMAP/SMTP.',
  ),
  MailProvider(
    id: 'aol',
    name: 'AOL Mail',
    icon: Icons.alternate_email_rounded,
    color: Color(0xFF3977C5),
    imapHost: 'imap.aol.com',
    smtpHost: 'smtp.aol.com',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['aol.com'],
    passwordUrl: 'https://login.aol.com/account/security',
    passwordHelp: 'Créez un mot de passe d’application dans la sécurité de votre compte AOL.',
  ),
  MailProvider(
    id: 'ovh',
    name: 'OVHcloud',
    icon: Icons.cloud_done_rounded,
    color: Color(0xFF123B6D),
    imapHost: 'ssl0.ovh.net',
    smtpHost: 'ssl0.ovh.net',
    domains: ['ovh.net'],
    passwordHelp: 'Utilisez l’adresse e-mail complète et le mot de passe de cette boîte. Pour les domaines personnalisés, vérifiez que le service est bien hébergé chez OVHcloud.',
  ),
  MailProvider(
    id: 'ionos',
    name: 'IONOS',
    icon: Icons.dns_rounded,
    color: Color(0xFF003D8F),
    imapHost: 'imap.ionos.fr',
    smtpHost: 'smtp.ionos.fr',
    domains: ['ionos.fr', 'ionos.com'],
    passwordHelp: 'Utilisez l’adresse e-mail complète et le mot de passe de la boîte IONOS.',
  ),
  MailProvider(
    id: 'mail-com',
    name: 'Mail.com',
    icon: Icons.mail_rounded,
    color: Color(0xFF0072C6),
    imapHost: 'imap.mail.com',
    smtpHost: 'smtp.mail.com',
    smtpPort: 587,
    smtpSsl: false,
    domains: ['mail.com'],
    passwordHelp: 'Vérifiez que l’accès IMAP est activé dans les paramètres de Mail.com et utilisez le mot de passe de messagerie demandé par le fournisseur.',
  ),
  MailProvider(
    id: 'bbox',
    name: 'Bouygues Telecom (Bbox)',
    icon: Icons.router_rounded,
    color: Color(0xFF00A5D9),
    imapHost: 'imap.bbox.fr',
    smtpHost: 'smtp.bbox.fr',
    domains: ['bbox.fr'],
    passwordHelp: 'Utilisez votre adresse Bbox complète et le mot de passe de votre boîte mail.',
  ),
  MailProvider(
    id: 'gandi',
    name: 'Gandi Mail',
    icon: Icons.domain_rounded,
    color: Color(0xFF5C3B9C),
    imapHost: 'mail.gandi.net',
    smtpHost: 'mail.gandi.net',
    passwordHelp: 'Utilisez votre adresse e-mail complète et le mot de passe de la boîte Gandi.',
  ),
  MailProvider(
    id: 'mailbox',
    name: 'mailbox.org',
    icon: Icons.lock_rounded,
    color: Color(0xFF3B8C58),
    imapHost: 'imap.mailbox.org',
    smtpHost: 'smtp.mailbox.org',
    domains: ['mailbox.org'],
    passwordHelp: 'Utilisez votre adresse complète et le mot de passe de la boîte. Avec la double authentification, créez un mot de passe pour les applications.',
  ),
  MailProvider(
    id: 'other',
    name: 'Autre fournisseur',
    icon: Icons.settings_ethernet_rounded,
    color: Color(0xFF5E6672),
    passwordHelp: 'PyramidMail essaie de trouver automatiquement les serveurs de votre fournisseur. Vous pouvez aussi saisir les paramètres IMAP et SMTP manuellement.',
  ),
];

MailProvider? providerForEmail(String email) {
  final at = email.lastIndexOf('@');
  if (at < 0) return null;
  final domain = email.substring(at + 1).toLowerCase().trim();
  for (final provider in kProviders) {
    if (provider.domains.contains(domain)) return provider;
  }
  return null;
}
