import 'package:enough_mail/enough_mail.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../mail_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

class ComposeScreen extends StatefulWidget {
  const ComposeScreen({super.key, required this.account, this.replyTo});
  final AccountConfig account;
  final MimeMessage? replyTo;

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final _to = TextEditingController();
  final _cc = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  bool _showCc = false;
  bool _busy = false;

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void initState() {
    super.initState();
    final r = widget.replyTo;
    if (r != null) {
      _to.text = senderEmail(r);
      final s = subjectOf(r);
      _subject.text = s.toLowerCase().startsWith('re:') ? s : 'Re: $s';
      var original = r.decodeTextPlainPart() ?? '';
      if (original.isEmpty) {
        original = (r.decodeTextHtmlPart() ?? '')
            .replaceAll(RegExp(r'<(style|script)[^>]*>.*?</\1>', dotAll: true), '')
            .replaceAll(RegExp(r'<[^>]+>'), ' ')
            .replaceAll(RegExp(r'[ \t]+'), ' ')
            .trim();
      }
      if (original.length > 4000) original = original.substring(0, 4000);
      final date = r.decodeDate();
      final when = date == null ? '' : 'Le ${DateFormat('d MMM y à HH:mm', 'fr_FR').format(date.toLocal())}, ';
      final quoted = original.split('\n').map((l) => '> ${l.trimRight()}').join('\n');
      _body.text = '\n\n$when${senderName(r)} a écrit :\n$quoted';
      _body.selection = const TextSelection.collapsed(offset: 0);
    }
  }

  @override
  void dispose() {
    _to.dispose();
    _cc.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  List<MailAddress> _parse(String s) {
    return s
        .split(RegExp(r'[;,]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .map((e) {
      final m = RegExp(r'^(.*)<([^>]+)>$').firstMatch(e);
      if (m != null) {
        return MailAddress(m.group(1)!.trim().replaceAll('"', ''), m.group(2)!.trim());
      }
      return MailAddress('', e);
    }).toList();
  }

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final to = _parse(_to.text);
    final cc = _parse(_cc.text);
    if (to.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Ajoutez au moins un destinataire.')));
      return;
    }
    final bad = [...to, ...cc].where((a) => !_emailRe.hasMatch(a.email)).toList();
    if (bad.isNotEmpty) {
      messenger.showSnackBar(SnackBar(content: Text('Adresse invalide : ${bad.first.email}')));
      return;
    }
    setState(() => _busy = true);
    try {
      await MailService.instance.send(
        to: to,
        cc: cc,
        subject: _subject.text.trim().isEmpty ? '(Sans objet)' : _subject.text.trim(),
        body: _body.text,
        replyTo: widget.replyTo,
      );
      messenger.showSnackBar(const SnackBar(content: Text('Message envoyé')));
      nav.pop(true);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Envoi impossible : ${MailService.explain(e)}')));
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _dec(String label, {Widget? suffix}) => InputDecoration(
        labelText: label,
        border: InputBorder.none,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.replyTo == null ? 'Nouveau message' : 'Répondre'),
        actions: [
          if (_busy)
            const Padding(
                padding: EdgeInsets.all(16),
                child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)))
          else
            IconButton(tooltip: 'Envoyer', onPressed: _send, icon: const Icon(Icons.send_rounded)),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 24), children: [
            Container(
              decoration: BoxDecoration(color: cardColor(context), borderRadius: BorderRadius.circular(kRadius)),
              child: Column(children: [
                ListTile(
                  title: Text('De : ${widget.account.displayName} <${widget.account.email}>',
                      overflow: TextOverflow.ellipsis),
                ),
                const Divider(height: 1),
                TextField(
                  controller: _to,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _dec('À',
                      suffix: IconButton(
                          tooltip: 'Cc',
                          icon: Icon(_showCc ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                          onPressed: () => setState(() => _showCc = !_showCc))),
                ),
                if (_showCc) ...[
                  const Divider(height: 1),
                  TextField(controller: _cc, keyboardType: TextInputType.emailAddress, decoration: _dec('Cc')),
                ],
                const Divider(height: 1),
                TextField(controller: _subject, decoration: _dec('Objet')),
                const Divider(height: 1),
                TextField(
                  controller: _body,
                  minLines: 12,
                  maxLines: null,
                  keyboardType: TextInputType.multiline,
                  decoration: _dec('Message'),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
