import 'dart:async';
import 'dart:io';

import 'package:enough_mail/enough_mail.dart';

import 'models.dart';

class MailException implements Exception {
  MailException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Toute la logique IMAP/SMTP de PyramidMail. Aucun serveur tiers : connexion directe au fournisseur.
class MailService {
  MailService._();
  static final MailService instance = MailService._();

  static const Duration _timeout = Duration(seconds: 25);
  static const List<String> _autoSavesSent = ['gmail', 'yahoo', 'outlook', 'office365'];

  ImapClient? _imap;
  AccountConfig? _account;
  Future<void> _tail = Future.value();

  // ───────────────────────── Connexions ─────────────────────────

  static Future<ImapClient> _openImap(AccountConfig a) async {
    final c = ImapClient(isLogEnabled: false);
    try {
      await c.connectToServer(a.imapHost, a.imapPort, isSecure: a.imapSsl).timeout(_timeout);
      if (!a.imapSsl) await c.startTls();
      await c.login(a.username, a.password).timeout(_timeout);
      return c;
    } catch (_) {
      try {
        await c.disconnect();
      } catch (_) {}
      rethrow;
    }
  }

  static Future<SmtpClient> _openSmtp(AccountConfig a) async {
    final c = SmtpClient('pyramidmail.local', isLogEnabled: false);
    try {
      await c.connectToServer(a.smtpHost, a.smtpPort, isSecure: a.smtpSsl).timeout(_timeout);
      await c.ehlo();
      if (!a.smtpSsl) await c.startTls();
      try {
        await c.authenticate(a.username, a.password, AuthMechanism.plain);
      } on SmtpException {
        await c.authenticate(a.username, a.password, AuthMechanism.login);
      }
      return c;
    } catch (_) {
      try {
        await c.disconnect();
      } catch (_) {}
      rethrow;
    }
  }

  /// Test réel : connexion + authentification IMAP puis SMTP.
  static Future<void> testConnection(AccountConfig a) async {
    ImapClient imap;
    try {
      imap = await _openImap(a);
    } catch (e) {
      throw MailException('Réception (IMAP ${a.imapHost}:${a.imapPort}) : ${explain(e)}');
    }
    try {
      await imap.logout();
    } catch (_) {}
    try {
      await imap.disconnect();
    } catch (_) {}

    SmtpClient smtp;
    try {
      smtp = await _openSmtp(a);
    } catch (e) {
      throw MailException('Envoi (SMTP ${a.smtpHost}:${a.smtpPort}) : ${explain(e)}');
    }
    try {
      await smtp.quit();
    } catch (_) {}
    try {
      await smtp.disconnect();
    } catch (_) {}
  }

  /// Autodétection des serveurs (autoconfig Mozilla / ISPDB / DNS), sans clé API.
  static Future<AccountConfig?> autodetect({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final cfg = await Discover.discover(email).timeout(const Duration(seconds: 30));
    if (cfg == null) return null;
    final imap = cfg.preferredIncomingImapServer;
    final smtp = cfg.preferredOutgoingSmtpServer;
    if (imap == null || smtp == null) return null;
    final imapHost = imap.hostname;
    final smtpHost = smtp.hostname;
    if (imapHost == null || smtpHost == null) return null;
    return AccountConfig(
      email: email,
      password: password,
      displayName: displayName,
      imapHost: imapHost,
      imapPort: imap.port ?? 993,
      imapSsl: imap.socketType == SocketType.ssl,
      smtpHost: smtpHost,
      smtpPort: smtp.port ?? 465,
      smtpSsl: smtp.socketType == SocketType.ssl,
    );
  }

  /// Message d'erreur lisible en français.
  static String explain(Object e) {
    if (e is MailException) return e.message;
    final raw = e.toString();
    final s = raw.toLowerCase();
    if (e is TimeoutException) {
      return 'Le serveur ne répond pas (délai dépassé). Vérifiez votre connexion et l’adresse du serveur.';
    }
    if (e is HandshakeException || e is TlsException || s.contains('handshake') || s.contains('certificate')) {
      return 'Connexion sécurisée impossible (TLS/certificat). Vérifiez le port et le mode SSL/TLS ou STARTTLS.';
    }
    if (e is SocketException || s.contains('failed host lookup') || s.contains('socketexception')) {
      return 'Serveur injoignable. Vérifiez votre connexion Internet et le nom du serveur.';
    }
    if (s.contains('authenticationfailed') ||
        s.contains('invalid credentials') ||
        s.contains('login failed') ||
        s.contains('authentication') ||
        s.contains('535') ||
        s.contains('app password') ||
        s.contains('application-specific') ||
        s.contains('web login required')) {
      return 'Identifiants refusés. Utilisez un mot de passe d’application (pas votre mot de passe habituel) et vérifiez que l’accès IMAP est activé.';
    }
    final short = raw.length > 160 ? raw.substring(0, 160) : raw;
    return 'Erreur inattendue : $short';
  }

  // ───────────────────────── Session IMAP ─────────────────────────

  Future<void> connect(AccountConfig a) async {
    await close();
    _account = a;
    _imap = await _openImap(a);
  }

  Future<void> close() async {
    final c = _imap;
    _imap = null;
    if (c != null) {
      try {
        await c.logout();
      } catch (_) {}
      try {
        await c.disconnect();
      } catch (_) {}
    }
  }

  /// Exécute les opérations IMAP l'une après l'autre, avec une reconnexion automatique.
  Future<T> _run<T>(Future<T> Function(ImapClient c) op) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await _runInner(op));
      } catch (e, s) {
        completer.completeError(e, s);
      }
    });
    return completer.future;
  }

  Future<T> _runInner<T>(Future<T> Function(ImapClient c) op) async {
    final a = _account;
    if (a == null) throw MailException('Aucun compte actif.');
    try {
      final c = _imap ??= await _openImap(a);
      return await op(c).timeout(const Duration(seconds: 60));
    } catch (_) {
      await close();
      _imap = await _openImap(a);
      return await op(_imap!).timeout(const Duration(seconds: 60));
    }
  }

  int _rank(Mailbox b) {
    if (b.isInbox) return 0;
    if (b.isDrafts) return 1;
    if (b.isSent) return 2;
    if (b.isArchive) return 3;
    if (b.isJunk) return 4;
    if (b.isTrash) return 5;
    return 6;
  }

  Future<List<Mailbox>> listMailboxes() => _run((c) async {
        final all = await c.listMailboxes();
        final list = all.where((b) => !b.flags.contains(MailboxFlag.noSelect)).toList();
        list.sort((x, y) {
          final r = _rank(x).compareTo(_rank(y));
          return r != 0 ? r : x.name.toLowerCase().compareTo(y.name.toLowerCase());
        });
        return list;
      });

  /// Chargement rapide : uniquement les en-têtes (expéditeur, objet, date, drapeaux).
  Future<List<MimeMessage>> fetchHeaders(Mailbox box, {int count = 30}) => _run((c) async {
        final selected = await c.selectMailbox(box);
        if (selected.messagesExists == 0) return <MimeMessage>[];
        final res = await c.fetchRecentMessages(
          messageCount: count,
          criteria: '(UID FLAGS BODY.PEEK[HEADER.FIELDS (FROM TO SUBJECT DATE MESSAGE-ID)])',
        );
        final msgs = res.messages.toList();
        final epoch = DateTime.fromMillisecondsSinceEpoch(0);
        msgs.sort((a, b) => (b.decodeDate() ?? epoch).compareTo(a.decodeDate() ?? epoch));
        return msgs;
      });

  /// Télécharge le message complet (corps texte/HTML) et le marque comme lu.
  Future<MimeMessage> fetchFull(Mailbox box, MimeMessage header) => _run((c) async {
        await c.selectMailbox(box);
        final uid = header.uid;
        final seq = header.sequenceId;
        final FetchImapResult res;
        if (uid != null) {
          res = await c.uidFetchMessage(uid, 'BODY.PEEK[]');
        } else if (seq != null) {
          res = await c.fetchMessage(seq, 'BODY.PEEK[]');
        } else {
          throw MailException('Message introuvable.');
        }
        if (res.messages.isEmpty) {
          throw MailException('Message introuvable (il a peut-être été supprimé).');
        }
        if (!header.isSeen && uid != null) {
          try {
            await c.uidStore(MessageSequence.fromId(uid, isUid: true), [MessageFlags.seen]);
            header.isSeen = true;
          } catch (_) {}
        }
        return res.messages.first;
      });

  // ───────────────────────── Envoi ─────────────────────────

  Future<void> send({
    required List<MailAddress> to,
    List<MailAddress> cc = const [],
    required String subject,
    required String body,
    MimeMessage? replyTo,
  }) async {
    final a = _account;
    if (a == null) throw MailException('Aucun compte actif.');
    final from = MailAddress(a.displayName, a.email);

    final MessageBuilder b;
    if (replyTo != null) {
      b = MessageBuilder.prepareReplyToMessage(replyTo, from, replyAll: false, quoteOriginalText: false);
    } else {
      b = MessageBuilder()..from = [from];
    }
    b.to = to;
    if (cc.isNotEmpty) b.cc = cc;
    b.subject = subject;
    b.addText(body);
    final mime = b.buildMimeMessage();

    final smtp = await _openSmtp(a);
    try {
      await smtp.sendMessage(mime);
    } finally {
      try {
        await smtp.quit();
      } catch (_) {}
      try {
        await smtp.disconnect();
      } catch (_) {}
    }

    // Les fournisseurs qui ne classent pas eux-mêmes dans « Envoyés » : copie via IMAP.
    final host = a.imapHost.toLowerCase();
    if (!_autoSavesSent.any(host.contains)) {
      try {
        await _run((c) async {
          final boxes = await c.listMailboxes();
          Mailbox? sent;
          for (final m in boxes) {
            if (m.isSent) {
              sent = m;
              break;
            }
          }
          if (sent != null) {
            await c.appendMessage(mime, targetMailbox: sent, flags: [MessageFlags.seen]);
          }
        });
      } catch (_) {}
    }
  }
}
