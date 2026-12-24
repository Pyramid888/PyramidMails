import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:enough_mail/enough_mail.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:crypto/crypto.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

const List<String> gmailOAuthScopes = <String>['https://mail.google.com/'];

const String googleAndroidOAuthClientId =
    '340611064076-qchue4lqddnu1gar6rs5not2a3ktf53h.apps.googleusercontent.com';
const String googleWebOAuthClientId =
    '340611064076-k3hs5viqvm51onnhs2qr85r5hjbus66o.apps.googleusercontent.com';
const String googleWindowsOAuthClientId =
    '340611064076-umain2ib6jh031e6pboo4oppsc32mnp7.apps.googleusercontent.com';
const String googleWindowsOAuthClientSecret =
    String.fromEnvironment('GOOGLE_WINDOWS_CLIENT_SECRET');
const String googleIosOAuthClientId =
    '340611064076-29ode0goers2nh91fkekf40it6ia5e83.apps.googleusercontent.com';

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
    this.refreshToken = '',
  });

  final String email;
  final String displayName;
  final String refreshToken;
}

class GmailOAuthService {
  GmailOAuthService._();

  static final GmailOAuthService instance = GmailOAuthService._();

  final GoogleSignIn _signIn = GoogleSignIn.instance;
  bool _initialized = false;
  Future<void>? _initializing;
  GoogleSignInAccount? _currentUser;

  Future<void> _ensureMobileInitialized() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      throw const GmailOAuthException(
        'Cette méthode de connexion Google n’est pas disponible sur cette plateforme.',
      );
    }
    if (Platform.isIOS && googleIosOAuthClientId.isEmpty) {
      throw const GmailOAuthException('Le client OAuth iOS n’est pas configuré.');
    }
    if (_initialized) return;

    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _initializeMobile();
    _initializing = future;
    try {
      await future;
    } catch (_) {
      _initializing = null;
      rethrow;
    }
  }

  Future<void> _initializeMobile() async {
    // Android is matched by package name and signing SHA-1. The Web client
    // is required separately as serverClientId by google_sign_in on Android.
    await _signIn.initialize(
      clientId: Platform.isIOS ? googleIosOAuthClientId : null,
      serverClientId: googleWebOAuthClientId,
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
    if (Platform.isWindows) return _signInWindows();
    await _ensureMobileInitialized();

    if (!_signIn.supportsAuthenticate()) {
      throw const GmailOAuthException(
        'La fenêtre de connexion Google native n’est pas disponible sur cette plateforme.',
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
        'La connexion Google a échoué. Vérifiez le client OAuth mobile, le package Android, '
        'la SHA-1 et l’écran de consentement Google. Détail : $details',
      );
    }
  }

  Future<GmailOAuthIdentity> _signInWindows() async {
    if (googleWindowsOAuthClientSecret.isEmpty) {
      throw const GmailOAuthException(
        'La connexion Google Windows n’est pas configurée. Ajoutez le secret GOOGLE_WINDOWS_CLIENT_SECRET dans les secrets GitHub Actions, puis reconstruisez l’installateur.',
      );
    }
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final redirectUri = Uri(
      scheme: 'http',
      host: '127.0.0.1',
      port: server.port,
    );
    final verifier = _randomUrlSafe(64);
    final challenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    final state = _randomUrlSafe(48);

    final authUri = Uri.https(
      'accounts.google.com',
      '/o/oauth2/v2/auth',
      {
        'client_id': googleWindowsOAuthClientId,
        'redirect_uri': redirectUri.toString(),
        'response_type': 'code',
        'scope': 'openid email profile https://mail.google.com/',
        'access_type': 'offline',
        'prompt': 'consent',
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );

    try {
      final callback = server.first.timeout(const Duration(minutes: 3));
      final launched = await launchUrl(
        authUri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const GmailOAuthException(
          'Impossible d’ouvrir le navigateur pour la connexion Google.',
        );
      }

      final request = await callback;
      final remoteAddress = request.connectionInfo?.remoteAddress;
      if (remoteAddress == null || !remoteAddress.isLoopback) {
        request.response.statusCode = HttpStatus.forbidden;
        request.response.write('Connexion refusée.');
        await request.response.close();
        throw const GmailOAuthException(
          'La réponse OAuth ne provient pas de la connexion locale attendue.',
        );
      }

      final parameters = request.uri.queryParameters;
      if (parameters['state'] != state) {
        request.response.statusCode = HttpStatus.badRequest;
        request.response.write('État OAuth invalide. Revenez dans StrasseMails.');
        await request.response.close();
        throw const GmailOAuthException(
          'La vérification de sécurité de Google a échoué. Recommencez la connexion.',
        );
      }

      final authorizationError = parameters['error'];
      if (authorizationError != null) {
        request.response.statusCode = HttpStatus.ok;
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          '<!doctype html><html><meta charset="utf-8"><title>StrasseMails</title>'
          '<body><h2>Connexion Google non terminée</h2>'
          '<p>Vous pouvez fermer cette fenêtre et revenir dans StrasseMails.</p></body></html>',
        );
        await request.response.close();
        throw GmailOAuthException(
          authorizationError == 'access_denied'
              ? 'La demande d’accès Gmail a été refusée.'
              : 'Google a interrompu la connexion : $authorizationError',
        );
      }

      final code = parameters['code'];
      if (code == null || code.isEmpty) {
        request.response.statusCode = HttpStatus.badRequest;
        request.response.write('Code de connexion absent.');
        await request.response.close();
        throw const GmailOAuthException(
          'Google n’a pas renvoyé le code de connexion attendu.',
        );
      }

      request.response.statusCode = HttpStatus.ok;
      request.response.headers.contentType = ContentType.html;
      request.response.headers.set('X-Content-Type-Options', 'nosniff');
      request.response.write(
        '<!doctype html><html><meta charset="utf-8"><title>StrasseMails</title>'
        '<body><h2>Connexion réussie</h2>'
        '<p>Vous pouvez fermer cette fenêtre et revenir dans StrasseMails.</p></body></html>',
      );
      await request.response.close();

      final tokens = await _postGoogleToken({
        'client_id': googleWindowsOAuthClientId,
        'client_secret': googleWindowsOAuthClientSecret,
        'code': code,
        'code_verifier': verifier,
        'grant_type': 'authorization_code',
        'redirect_uri': redirectUri.toString(),
      });

      final accessToken = tokens['access_token'] as String?;
      final refreshToken = tokens['refresh_token'] as String?;
      if (accessToken == null || accessToken.isEmpty ||
          refreshToken == null || refreshToken.isEmpty) {
        throw const GmailOAuthException(
          'Google n’a pas renvoyé les jetons nécessaires à la connexion de bureau. '
          'Vérifiez que le client Windows est de type Application de bureau.',
        );
      }

      final profile = await _getGoogleProfile(accessToken);
      final email = (profile['email'] as String? ?? '').trim();
      if (email.isEmpty) {
        throw const GmailOAuthException(
          'Google n’a pas renvoyé l’adresse du compte connecté.',
        );
      }

      return GmailOAuthIdentity(
        email: email,
        displayName: (profile['name'] as String? ?? '').trim(),
        refreshToken: refreshToken,
      );
    } on TimeoutException {
      throw const GmailOAuthException(
        'La connexion Google a expiré. Relancez-la et terminez l’autorisation dans le navigateur.',
      );
    } on GmailOAuthException {
      rethrow;
    } catch (error) {
      throw GmailOAuthException(
        'La connexion Google sur Windows a échoué. Vérifiez que le client Windows est de type '
        'Application de bureau et que le flux OAuth local est autorisé. Détail : $error',
      );
    } finally {
      await server.close(force: true);
    }
  }

  String _randomUrlSafe(int length) {
    const alphabet =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';
    final random = Random.secure();
    return List<String>.generate(
      length,
      (_) => alphabet[random.nextInt(alphabet.length)],
      growable: false,
    ).join();
  }

  Future<Map<String, dynamic>> _postGoogleToken(
    Map<String, String> parameters,
  ) async {
    final client = HttpClient();
    try {
      final request = await client.postUrl(
        Uri.https('oauth2.googleapis.com', '/token'),
      );
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
        charset: 'utf-8',
      );
      request.write(Uri(queryParameters: parameters).query);
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const GmailOAuthException('Réponse OAuth Google invalide.');
      }
      final data = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final description = data['error_description'] ?? data['error'] ?? 'erreur inconnue';
        throw GmailOAuthException('Google a refusé le jeton : $description');
      }
      return data;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _getGoogleProfile(String accessToken) async {
    final client = HttpClient();
    try {
      final request = await client.getUrl(
        Uri.https('openidconnect.googleapis.com', '/v1/userinfo'),
      );
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw GmailOAuthException(
          'Impossible de lire le profil Google : $body',
        );
      }
      final decoded = jsonDecode(body);
      if (decoded is! Map) {
        throw const GmailOAuthException('Profil Google invalide.');
      }
      return Map<String, dynamic>.from(decoded);
    } finally {
      client.close(force: true);
    }
  }

  Future<String> accessTokenFor(AccountConfig account) async {
    if (Platform.isWindows) {
      if (account.oauthRefreshToken.isEmpty) {
        throw const GmailOAuthException(
          'Le jeton de renouvellement Google est absent. Reconnectez ce compte Gmail.',
        );
      }
      final tokens = await _postGoogleToken({
        'client_id': googleWindowsOAuthClientId,
        'client_secret': googleWindowsOAuthClientSecret,
        'refresh_token': account.oauthRefreshToken,
        'grant_type': 'refresh_token',
      });
      final token = tokens['access_token'] as String?;
      if (token == null || token.isEmpty) {
        throw const GmailOAuthException(
          'Google n’a pas renouvelé le jeton Gmail. Reconnectez ce compte.',
        );
      }
      return token;
    }

    await _ensureMobileInitialized();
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
    if (user.email.toLowerCase() != account.email.toLowerCase()) {
      throw GmailOAuthException(
        'Le compte Google connecté (${user.email}) ne correspond pas à ${account.email}. '
        'Reconnectez la bonne adresse depuis « Ajouter un compte » > « Gmail ».',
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

class StrasseMailException implements Exception {
  StrasseMailException(this.message);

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
        final accessToken = await GmailOAuthService.instance.accessTokenFor(account);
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
    final client = SmtpClient('strassemail.local', isLogEnabled: false);
    try {
      await client
          .connectToServer(account.smtpHost, account.smtpPort, isSecure: account.smtpSsl)
          .timeout(_connectionTimeout);
      await client.ehlo().timeout(_connectionTimeout);
      if (!account.smtpSsl) {
        await client.startTls().timeout(_connectionTimeout);
      }
      if (account.useOAuth) {
        final accessToken = await GmailOAuthService.instance.accessTokenFor(account);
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
      throw StrasseMailException(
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
      throw StrasseMailException(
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
      throw StrasseMailException(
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
    if (error is StrasseMailException) return error.message;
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
      throw StrasseMailException('Aucun compte actif.');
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
          throw StrasseMailException('Message introuvable.');
        }

        if (result.messages.isEmpty) {
          throw StrasseMailException('Ce message est introuvable ou a été supprimé.');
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
      throw StrasseMailException('Aucun compte actif.');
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
