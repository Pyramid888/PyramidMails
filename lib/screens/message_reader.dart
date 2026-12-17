import 'package:enough_mail/enough_mail.dart';
import 'package:enough_mail_flutter/enough_mail_flutter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../mail_service.dart';
import '../models.dart';
import '../task_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'compose_screen.dart';

/// Lecteur de message (sans Scaffold) : utilisé en page complète sur mobile et dans le volet droit sous Windows.
class MessageReader extends StatefulWidget {
  const MessageReader({
    super.key,
    required this.account,
    required this.mailbox,
    required this.header,
    this.onChanged,
  });

  final AccountConfig account;
  final Mailbox mailbox;
  final MimeMessage header;
  final VoidCallback? onChanged;

  @override
  State<MessageReader> createState() => _MessageReaderState();
}

class _MessageReaderState extends State<MessageReader> {
  MimeMessage? _full;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final full = await MailService.instance.fetchFull(widget.mailbox, widget.header);
      if (!mounted) return;
      setState(() => _full = full);
      widget.onChanged?.call();
    } catch (e) {
      if (mounted) setState(() => _error = MailService.explain(e));
    }
  }

  Future<void> _reply() async {
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => ComposeScreen(account: widget.account, replyTo: _full ?? widget.header),
    ));
  }

  Future<void> _createTask() async {
    final h = widget.header;
    final title = TextEditingController(text: subjectOf(h));
    final notes = TextEditingController(text: 'De : ${senderName(h)} <${senderEmail(h)}>');
    DateTime? due;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Créer une tâche'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'Titre')),
              const SizedBox(height: 8),
              TextField(
                  controller: notes,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Notes')),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.event_rounded),
                  label: Text(due == null ? 'Ajouter une échéance' : DateFormat('d MMMM y', 'fr_FR').format(due!)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime.now().add(const Duration(days: 1)),
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 3650)),
                    );
                    if (d != null) setS(() => due = d);
                  },
                ),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Créer')),
          ],
        ),
      ),
    );
    final titleText = title.text.trim();
    final notesText = notes.text.trim();
    title.dispose();
    notes.dispose();
    if (ok != true || titleText.isEmpty) return;

    await TaskStore.instance.add(TaskItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: titleText,
      notes: notesText,
      createdAt: DateTime.now(),
      dueDate: due,
      source: {
        'app': 'pyramidmail',
        'account': widget.account.email,
        'mailbox': widget.mailbox.path,
        'uid': h.uid,
        'messageId': h.getHeaderValue('message-id'),
        'subject': subjectOf(h),
        'from': senderEmail(h),
      },
    ));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tâche créée')));
    }
  }

  Widget _body() {
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final full = _full;
    if (full == null) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(kRadius)),
        // Fond blanc + thème clair : les e-mails HTML restent lisibles en mode sombre.
        child: Theme(
          data: ThemeData(useMaterial3: true, brightness: Brightness.light),
          child: MimeMessageViewer(mimeMessage: full),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.header;
    final scheme = Theme.of(context).colorScheme;
    final name = senderName(h);
    final date = h.decodeDate();
    return Column(children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: cardColor(context), borderRadius: BorderRadius.circular(kRadius)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(subjectOf(h), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          Row(children: [
            SenderAvatar(seed: senderEmail(h).isEmpty ? name : senderEmail(h), label: name),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
                Text(senderEmail(h), style: TextStyle(color: scheme.outline, fontSize: 12), overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (date != null)
              Text(DateFormat('d MMM y, HH:mm', 'fr_FR').format(date.toLocal()),
                  style: TextStyle(color: scheme.outline, fontSize: 12)),
          ]),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        child: Row(children: [
          FilledButton.icon(
              onPressed: _reply, icon: const Icon(Icons.reply_rounded), label: const Text('Répondre')),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
              onPressed: _createTask,
              icon: const Icon(Icons.add_task_rounded),
              label: const Text('Créer une tâche')),
        ]),
      ),
      Expanded(child: _body()),
    ]);
  }
}
