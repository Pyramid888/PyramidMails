import 'package:flutter/material.dart';

/// Préréglage d'un fournisseur de messagerie.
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
  });

  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final String passwordHelp;
  final String? passwordUrl;
  final String imapHost;
  final int imapPort;
  final bool imapSsl; // true = SSL/TLS direct, false = STARTTLS
  final String smtpHost;
  final int smtpPort;
  final bool smtpSsl;
  final List<String> domains;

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
    smtpPort: 465,
    smtpSsl: true,
    domains: ['gmail.com', 'googlemail.com'],
    passwordUrl: 'https://myaccount.google.com/apppasswords',
    passwordHelp:
        'Activez d’abord la validation en deux étapes sur votre compte Google, puis créez un « mot de passe d’application » (16 caractères).',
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
    passwordHelp:
        'Sur account.apple.com : Connexion et sécurité > Mots de passe d’app. L’identifiant Apple doit avoir l’authentification à deux facteurs.',
  ),
  MailProvider(
    id: 'yahoo',
    name: 'Yahoo Mail',
    icon: Icons.alternate_email_rounded,
    color: Color(0xFF6001D2),
    imapHost: 'imap.mail.yahoo.com',
    smtpHost: 'smtp.mail.yahoo.com',
    smtpPort: 465,
    smtpSsl: true,
    domains: ['yahoo.com', 'yahoo.fr', 'ymail.com', 'rocketmail.com'],
    passwordUrl: 'https://login.yahoo.com/account/security',
    passwordHelp:
        'Compte Yahoo > Sécurité du compte > « Générer un mot de passe d’application ».',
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
    passwordHelp:
        'Dans GMX : Paramètres > Messagerie > POP3/IMAP, activez l’accès IMAP. Avec la double authentification, créez un mot de passe d’application dans « Sécurité ».',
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
    passwordUrl: 'https://account.live.com/proofs/manage',
    passwordHelp:
        'Compte Microsoft > Sécurité > Options de sécurité avancées > Mot de passe d’application (double vérification requise). Attention : Microsoft impose de plus en plus OAuth2, la connexion peut être refusée.',
  ),
  MailProvider(
    id: 'infomaniak',
    name: 'Infomaniak Mail',
    icon: Icons.shield_rounded,
    color: Color(0xFF0098FF),
    imapHost: 'mail.infomaniak.com',
    smtpHost: 'mail.infomaniak.com',
    smtpPort: 465,
    smtpSsl: true,
    domains: ['ik.me', 'infomaniak.ch'],
    passwordUrl: 'https://manager.infomaniak.com',
    passwordHelp:
        'Manager Infomaniak > Mail > votre adresse > « Mots de passe d’appareil » > Ajouter. Pour un domaine personnalisé hébergé chez eux, utilisez aussi ce préréglage.',
  ),
  MailProvider(
    id: 'other',
    name: 'Autre fournisseur (IMAP/SMTP manuel)',
    icon: Icons.settings_ethernet_rounded,
    color: Color(0xFF5E6672),
    passwordHelp:
        'Saisissez votre adresse : PyramidMail tente de détecter les serveurs automatiquement. Sinon, renseignez-les à la main. Utilisez un mot de passe d’application si votre fournisseur en propose un.',
  ),
];

/// Trouve un préréglage d'après le domaine de l'adresse (ou null).
MailProvider? providerForEmail(String email) {
  final at = email.lastIndexOf('@');
  if (at < 0) return null;
  final domain = email.substring(at + 1).toLowerCase().trim();
  for (final p in kProviders) {
    if (p.domains.contains(domain)) return p;
  }
  return null;
}
