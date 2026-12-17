import 'dart:async';
import 'dart:io';

import 'package:enough_mail/enough_mail.dart';

import 'models.dart';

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
      await client.login(account.username, account.password).timeout(_connectionTimeout);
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
      try {
        await client.authenticate(account.username, account.password, AuthMechanism.plain).timeout(_connectionTimeout);
      } on SmtpException {
        await client.authenticate(account.username, account.password, AuthMechanism.login).timeout(_connectionTimeout);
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

  Future<void> close() async {
    final client = _imap;
    _imap = null;
    _account = null;
    if (client == null) return;

    try {
      await client.logout().timeout(_connectionTimeout);
    } catch (_) {}
    try {
      await client.disconnect().timeout(_connectionTimeout);
    } catch (_) {}
  }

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
      await close();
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
