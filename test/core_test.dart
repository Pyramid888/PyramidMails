import 'package:flutter_test/flutter_test.dart';
import 'package:strasse_mail/models.dart';
import 'package:strasse_mail/providers.dart';

void main() {
  group('Fournisseurs', () {
    test('reconnaît les principaux domaines', () {
      expect(providerForEmail('test@gmail.com')?.id, 'gmail');
      expect(providerForEmail('test@orange.fr')?.id, 'orange');
      expect(providerForEmail('test@sfr.fr')?.id, 'sfr');
      expect(providerForEmail('test@laposte.net')?.id, 'laposte');
      expect(providerForEmail('test@fastmail.com')?.id, 'fastmail');
      expect(providerForEmail('test@bbox.fr')?.id, 'bbox');
      expect(providerForEmail('test@mailbox.org')?.id, 'mailbox');
    });

    test('signale les comptes Microsoft qui nécessitent OAuth2', () {
      final provider = providerForEmail('test@outlook.com');
      expect(provider, isNotNull);
      expect(provider!.requiresOAuth, isTrue);
    });

    test('laisse les domaines inconnus en configuration manuelle', () {
      expect(providerForEmail('test@exemple-inconnu.fr'), isNull);
      expect(kProviders.any((provider) => provider.isManual), isTrue);
    });
  });

  test('conserve les paramètres du compte après sérialisation', () {
    final account = AccountConfig(
      email: 'personne@example.com',
      password: 'mot-de-passe-test',
      displayName: 'Personne',
      username: 'personne@example.com',
      providerId: 'gmail',
      useOAuth: true,
      oauthRefreshToken: 'refresh-token-test',
      imapHost: 'imap.gmail.com',
      imapPort: 993,
      imapSsl: true,
      smtpHost: 'smtp.example.com',
      smtpPort: 465,
      smtpSsl: true,
    );

    final restored = AccountConfig.fromJson(account.toJson());

    expect(restored.email, account.email);
    expect(restored.username, account.username);
    expect(restored.providerId, account.providerId);
    expect(restored.useOAuth, isTrue);
    expect(restored.oauthRefreshToken, 'refresh-token-test');
    expect(restored.imapHost, account.imapHost);
    expect(restored.imapPort, account.imapPort);
    expect(restored.smtpHost, account.smtpHost);
    expect(restored.smtpPort, account.smtpPort);
  });
}
