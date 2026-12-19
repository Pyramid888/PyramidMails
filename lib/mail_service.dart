import 'dart:async';
import 'dart:io';

import 'package:enough_mail/enough_mail.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'models.dart';

const List<String> gmailOAuthScopes = <String>['https://mail.google.com/'];

class GmailOAuthException implements Exception {
  const GmailOAuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

class GmailOAuthIdentity {
  const GmailOAuthIdentity({
    required this.email,
    required this.displayName,
  });

  final String email;
  final String displayName;
}

class GmailOAuthService {
  GmailOAuthService._();

  static final GmailOAuthService instance = GmailOAuthService._();
  static const String _webClientId =
      String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');
  static const String _iosClientId =
      String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');

  final GoogleSignIn _signIn = GoogleSignIn.instance;
  bool _initialized = false;
  Future<void>? _initializing;
  GoogleSignInAccount? _currentUser;

  Future<void> _ensureInitialized() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const GmailOAuthException(
        'La connexion Gmail avec Google est disponible dans cette version sur Android et iOS. '
        'Sur Windows, utilisez un autre fournisseur ou un mot de passe d’application si Google l’autorise.',
      );
    }
    if (_webClientId.trim().isEmpty) {
      throw const GmailOAuthException(
        'La configuration Google manque : ajoutez la variable GOOGLE_WEB_CLIENT_ID aux variables de compilation.',
      );
    }
    if (Platform.isIOS && _iosClientId.trim().isEmpty) {
      throw const GmailOAuthException(
        'La configuration iOS manque : ajoutez la variable GOOGLE_IOS_CLIENT_ID aux variables de compilation.',
      );
    }
    if (_initialized) return;
    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _initialize();
    _initializing = future;
    try {
      await future;
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<void> _initialize() async {
    await _signIn.initialize(
      clientId: Platform.isIOS ? _iosClientId.trim() : null,
      serverClientId: _webClientId.trim(),
    );
    _initialized = true;
    final restore = _signIn.attemptLightweightAuthentication();
    if (restore != null) {
      try {
        _currentUser = await restore;
      } catch (_) {
        _currentUser = null;
      }
    }
  }

  Future<GmailOAuthIdentity> signIn() async {
    await _ensureInitialized();
    if (!_signIn.supportsAuthenticate()) {
      throw const GmailOAuthException(
        'Cette plateforme ne prend pas en charge la fenêtre de connexion Google intégrée.',
      );
    }
    try {
      final user = await _signIn.authenticate(scopeHint: gmailOAuthScopes);
      final authorization =
          await user.authorizationClient.authorizeScopes(gmailOAuthScopes);
      if (authorization.accessToken.isEmpty) {
        throw const GmailOAuthException(
          'Google n’a pas fourni de jeton d’accès Gmail.',
        );
      }
      _currentUser = user;
      return GmailOAuthIdentity(
        email: user.email,
        displayName: (user.displayName ?? '').trim(),
      );
    } on GmailOAuthException {
      rethrow;
    } catch (error) {
      final details = error.toString();
      final normalized = details.toLowerCase();
      if (normalized.contains('cancel') || normalized.contains('sign_in_canceled')) {
        throw const GmailOAuthException('La connexion Google a été annulée.');
      }
      throw GmailOAuthException(
        'La connexion Google a échoué. Vérifiez les identifiants OAuth, le consentement Gmail et la liste des utilisateurs de test dans Google Cloud. Détail : $details',
      );
    }
  }

  Future<String> accessTokenFor(String email) async {
    await _ensureInitialized();
    var user = _currentUser;
    if (user == null) {
      final restore = _signIn.attemptLightweightAuthentication();
      if (restore != null) {
        try {
          user = await restore;
          _currentUser = user;
        } catch (_) {
          user = null;
        }
      }
    }
    if (user == null) {
      throw const GmailOAuthException(
        'La session Google n’est plus disponible. Ouvrez « Ajouter un compte » > « Gmail » > « Continuer avec Google » pour reconnecter cette boîte.',
      );
    }
    if (user.email.toLowerCase() != email.toLowerCase()) {
      throw GmailOAuthException(
        'Le compte Google connecté (${user.email}) ne correspond pas à $email. Reconnectez la bonne adresse depuis « Ajouter un compte » > « Gmail ».',
      );
    }
    try {
      final authorization =
          await user.authorizationClient.authorizationForScopes(gmailOAuthScopes);
      if (authorization == null || authorization.accessToken.isEmpty) {
        throw const GmailOAuthException(
          'Google demande une nouvelle autorisation. Reconnectez cette boîte depuis « Ajouter un compte » > « Gmail » > « Continuer avec Google ».',
        );
      }
      return authorization.accessToken;
    } on GmailOAuthException {
      rethrow;
    } catch (error) {
      throw GmailOAuthException(
        'Impossible de renouveler l’autorisation Gmail sans intervention. Reconnectez le compte avec Google. Détail : $error',
      );
    }
  }
}

class PyramidMailException implements Exception {
  PyramidMailException(this.message);

  final String message;

  @override
  String toString() => message;
}

class MailService {
  MailService._();

  static final MailService instance = MailService._();
  static const Duration _connectionTimeout = Duration(seconds: 25);
  static const Duration _operationTimeout = Duration(seconds: 60);
  static const List<String> _providersSaveSentAutomatically = [
    'gmail',
    'yahoo',
    'outlook',
    'office365',
  ];

  ImapClient? _imap;
  AccountConfig? _account;
  Future<void> _queue = Future.value();

  static Future<ImapClient> _openImap(AccountConfig account) async {
    final client = ImapClient(isLogEnabled: false);
    try {
      await client
          .connectToServer(account.imapHost, account.imapPort, isSecure: account.imapSsl)
          .timeout(_connectionTimeout);
      if (!account.imapSsl) {
        await client.startTls().timeout(_connectionTimeout);
      }
      if (account.useOAuth) {
        final accessToken = await GmailOAuthService.instance.accessTokenFor(account.email);
        await client.authenticateWithOAuth2(account.username, accessToken).timeout(_connectionTimeout);
      } else {
        await client.login(account.username, account.password).timeout(_connectionTimeout);
      }
      return client;
    } catch (_) {
      try {
        await client.disconnect();
      } catch (_) {}
      rethrow;
    }
  }

  static Future<SmtpClient> _openSmtp(AccountConfig account) async {
    final client = SmtpClient('pyramidmail.local', isLogEnabled: false);
    try {
      await client
          .connectToServer(account.smtpHost, account.smtpPort, isSecure: account.smtpSsl)
          .timeout(_connectionTimeout);
      await client.ehlo().timeout(_connectionTimeout);
      if (!account.smtpSsl) {
        await client.startTls().timeout(_connectionTimeout);
      }
      if (account.useOAuth) {
        final accessToken = await GmailOAuthService.instance.accessTokenFor(account.email);
        await client.authenticate(account.username, accessToken, AuthMechanism.xoauth2).timeout(_connectionTimeout);
      } else {
        try {
          await client.authenticate(account.username, account.password, AuthMechanism.plain).timeout(_connectionTimeout);
        } on SmtpException {
          await client.authenticate(account.username, account.password, AuthMechanism.login).timeout(_connectionTimeout);
        }
      }
      return client;
    } catch (_) {
      try {
        await client.disconnect();
      } catch (_) {}
      rethrow;
    }
  }

  static Future<void> testConnection(AccountConfig account) async {
    late final ImapClient imap;
    try {
      imap = await _openImap(account);
    } catch (error) {
      throw PyramidMailException(
        'Réception (IMAP ${account.imapHost}:${account.imapPort}) : ${explain(error)}',
      );
    }

    try {
      await imap.logout();
    } catch (_) {}
    try {
      await imap.disconnect();
    } catch (_) {}

    late final SmtpClient smtp;
    try {
      smtp = await _openSmtp(account);
    } catch (error) {
      throw PyramidMailException(
        'Envoi (SMTP ${account.smtpHost}:${account.smtpPort}) : ${explain(error)}',
      );
    }

    try {
      await smtp.quit();
    } catch (_) {}
    try {
      await smtp.disconnect();
    } catch (_) {}
  }

  static Future<AccountConfig?> autodetect({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final discovered = await Discover.discover(
      email,
      forceSslConnection: true,
    ).timeout(const Duration(seconds: 30));
    if (discovered == null) return null;
    if (discovered.isFromInsecureSource) {
      throw PyramidMailException(
        'Les paramètres détectés proviennent d’une source non sécurisée. '
        'Saisissez les serveurs indiqués par votre fournisseur.',
      );
    }

    final incoming = discovered.preferredIncomingImapServer;
    final outgoing = discovered.preferredOutgoingSmtpServer;
    final incomingHost = incoming?.hostname;
    final outgoingHost = outgoing?.hostname;
    if (incoming == null || outgoing == null || incomingHost == null || outgoingHost == null) {
      return null;
    }

    return AccountConfig(
      email: email,
      password: password,
      displayName: displayName,
      username: incoming.getUserName(email) ?? email,
      imapHost: incomingHost,
      imapPort: incoming.port,
      imapSsl: incoming.socketType == SocketType.ssl,
      smtpHost: outgoingHost,
      smtpPort: outgoing.port,
      smtpSsl: outgoing.socketType == SocketType.ssl,
    );
  }

  static String explain(Object error) {
    if (error is PyramidMailException) return error.message;
    if (error is GmailOAuthException) return error.message;

    final raw = error.toString();
    final normalized = raw.toLowerCase();

    if (error is TimeoutException) {
      return 'Le serveur ne répond pas. Vérifiez votre connexion et les paramètres du compte.';
    }
    if (error is HandshakeException ||
        error is TlsException ||
        normalized.contains('handshake') ||
        normalized.contains('certificate')) {
      return 'La connexion sécurisée a échoué. Vérifiez le port et le réglage SSL/TLS ou STARTTLS.';
    }
    if (error is SocketException ||
        normalized.contains('failed host lookup') ||
        normalized.contains('socketexception') ||
        normalized.contains('connection refused') ||
        normalized.contains('connection reset')) {
      return 'Le serveur est injoignable. Vérifiez votre connexion Internet et le nom du serveur.';
    }
    if (normalized.contains('authenticationfailed') ||
        normalized.contains('invalid credentials') ||
        normalized.contains('login failed') ||
        normalized.contains('authentication') ||
        normalized.contains('535') ||
        normalized.contains('app password') ||
        normalized.contains('application-specific') ||
        normalized.contains('web login required')) {
      return 'Le fournisseur a refusé les identifiants. Vérifiez le mot de passe, l’accès IMAP et les éventuelles exigences de mot de passe d’application.';
    }

    final message = raw.length > 200 ? raw.substring(0, 200) : raw;
    return 'La connexion a échoué : $message';
  }

  static bool _isConnectionError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is HandshakeException ||
        error is TlsException) {
      return true;
    }
    final message = error.toString().toLowerCase();
    return message.contains('connection closed') ||
        message.contains('connection reset') ||
        message.contains('broken pipe') ||
        message.contains('socketexception') ||
        message.contains('unexpected end of file');
  }

  Future<void> connect(AccountConfig account) async {
    await close();
    _account = account;
    _imap = await _openImap(account);
  }

  Future<void> _disconnect({bool clearAccount = true}) async {
    final client = _imap;
    _imap = null;
    if (clearAccount) _account = null;
    if (client == null) return;

    try {
      await client.logout().timeout(_connectionTimeout);
    } catch (_) {}
    try {
      await client.disconnect().timeout(_connectionTimeout);
    } catch (_) {}
  }

  Future<void> close() => _disconnect();

  Future<T> _run<T>(
    Future<T> Function(ImapClient client) operation, {
    bool retryOnConnectionError = true,
  }) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(
          await _runOperation(operation, retryOnConnectionError: retryOnConnectionError),
        );
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<T> _runOperation<T>(
    Future<T> Function(ImapClient client) operation, {
    required bool retryOnConnectionError,
  }) async {
    final account = _account;
    if (account == null) {
      throw PyramidMailException('Aucun compte actif.');
    }

    try {
      final client = _imap ??= await _openImap(account);
      return await operation(client).timeout(_operationTimeout);
    } catch (error) {
      if (!retryOnConnectionError || !_isConnectionError(error)) {
        rethrow;
      }
      await _disconnect(clearAccount: false);
      _imap = await _openImap(account);
      return await operation(_imap!).timeout(_operationTimeout);
    }
  }

  int _mailboxRank(Mailbox mailbox) {
    if (mailbox.isInbox) return 0;
    if (mailbox.isDrafts) return 1;
    if (mailbox.isSent) return 2;
    if (mailbox.isArchive) return 3;
    if (mailbox.isJunk) return 4;
    if (mailbox.isTrash) return 5;
    return 6;
  }

  Future<List<Mailbox>> listMailboxes() => _run((client) async {
        final mailboxes = await client.listMailboxes();
        final selectable = mailboxes
            .where((mailbox) => !mailbox.flags.contains(MailboxFlag.noSelect))
            .toList();
        selectable.sort((a, b) {
          final rank = _mailboxRank(a).compareTo(_mailboxRank(b));
          return rank != 0 ? rank : a.name.toLowerCase().compareTo(b.name.toLowerCase());
        });
        return selectable;
      });

  Future<List<MimeMessage>> fetchHeaders(Mailbox mailbox, {int count = 30}) =>
      _run((client) async {
        final selected = await client.selectMailbox(mailbox);
        if (selected.messagesExists == 0) return <MimeMessage>[];

        final result = await client.fetchRecentMessages(
          messageCount: count,
          criteria: '(UID FLAGS BODY.PEEK[HEADER.FIELDS (FROM TO SUBJECT DATE MESSAGE-ID)])',
        );
        final messages = result.messages.toList();
        final oldest = DateTime.fromMillisecondsSinceEpoch(0);
        messages.sort(
          (a, b) => (b.decodeDate() ?? oldest).compareTo(a.decodeDate() ?? oldest),
        );
        return messages;
      });

  Future<MimeMessage> fetchFull(Mailbox mailbox, MimeMessage header) =>
      _run((client) async {
        await client.selectMailbox(mailbox);
        final uid = header.uid;
        final sequence = header.sequenceId;
        final FetchImapResult result;

        if (uid != null) {
          result = await client.uidFetchMessage(uid, 'BODY.PEEK[]');
        } else if (sequence != null) {
          result = await client.fetchMessage(sequence, 'BODY.PEEK[]');
        } else {
          throw PyramidMailException('Message introuvable.');
        }

        if (result.messages.isEmpty) {
          throw PyramidMailException('Ce message est introuvable ou a été supprimé.');
        }

        if (!header.isSeen && uid != null) {
          try {
            await client.uidStore(
              MessageSequence.fromId(uid, isUid: true),
              [MessageFlags.seen],
            );
            header.isSeen = true;
          } catch (_) {}
        }
        return result.messages.first;
      });

  Future<void> send({
    required List<MailAddress> to,
    List<MailAddress> cc = const [],
    required String subject,
    required String body,
    MimeMessage? replyTo,
  }) async {
    final account = _account;
    if (account == null) {
      throw PyramidMailException('Aucun compte actif.');
    }

    final from = MailAddress(account.displayName, account.email);
    final builder = replyTo == null
        ? (MessageBuilder()..from = [from])
        : MessageBuilder.prepareReplyToMessage(
            replyTo,
            from,
            replyAll: false,
            quoteOriginalText: false,
          );

    builder.to = to;
    if (cc.isNotEmpty) builder.cc = cc;
    builder.subject = subject;
    builder.addText(body);
    final message = builder.buildMimeMessage();

    final smtp = await _openSmtp(account);
    try {
      await smtp.sendMessage(message);
    } finally {
      try {
        await smtp.quit();
      } catch (_) {}
      try {
        await smtp.disconnect();
      } catch (_) {}
    }

    final host = account.imapHost.toLowerCase();
    if (!_providersSaveSentAutomatically.any(host.contains)) {
      try {
        await _run(
          (client) async {
            final mailboxes = await client.listMailboxes();
            Mailbox? sentMailbox;
            for (final mailbox in mailboxes) {
              if (mailbox.isSent) {
                sentMailbox = mailbox;
                break;
              }
            }
            if (sentMailbox != null) {
              await client.appendMessage(
                message,
                targetMailbox: sentMailbox,
                flags: [MessageFlags.seen],
              );
            }
          },
          retryOnConnectionError: false,
        );
      } catch (_) {}
    }
  }
}
