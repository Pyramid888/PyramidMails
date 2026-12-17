import 'package:enough_mail/enough_mail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../mail_service.dart';
import '../models.dart';
import '../task_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'compose_screen.dart';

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
    if (mounted) {
      setState(() {
        _error = null;
        _full = null;
      });
    }
    try {
      final message = await MailService.instance.fetchFull(widget.mailbox, widget.header);
      if (!mounted) return;
      setState(() => _full = message);
      widget.onChanged?.call();
    } catch (error) {
      if (mounted) setState(() => _error = MailService.explain(error));
    }
  }

  Future<void> _openLink(String? value) async {
    if (value == null || value.trim().isEmpty) return;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !['https', 'http', 'mailto'].contains(uri.scheme.toLowerCase())) {
      return;
    }
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  String _sanitizeHtml(String source) {
    return source
        .replaceAll(
          RegExp(
            r'<(script|style|iframe|object|embed|form|video|audio)\b[^>]*>[\s\S]*?</\1\s*>',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(RegExp(r'<(img|source|track)\b[^>]*\/?>', caseSensitive: false), '')
        .replaceAll(
          RegExp(r'''\s+(srcset|poster)\s*=\s*("[^"]*"|'[^']*')''', caseSensitive: false),
          '',
        )
        .replaceAll(
          RegExp(r"""\s+on[a-z]+\s*=\s*("[^"]*"|'[^']*')""", caseSensitive: false, dotAll: true),
          '',
        )
        .replaceAll(
          RegExp(r'url\s*\([^)]*\)', caseSensitive: false),
          'none',
        );
  }

  Future<void> _reply() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ComposeScreen(
          account: widget.account,
          replyTo: _full ?? widget.header,
        ),
      ),
    );
  }

  Future<void> _createTask() async {
    final header = widget.header;
    final titleController = TextEditingController(text: subjectOf(header));
    final notesController = TextEditingController(
      text: 'De : ${senderName(header)} <${senderEmail(header)}>',
    );
    DateTime? dueDate;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Créer une tâche'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Titre'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesController,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.event_rounded),
                    label: Text(
                      dueDate == null
                          ? 'Ajouter une échéance'
                          : DateFormat('d MMMM y', 'fr_FR').format(dueDate!),
                    ),
                    onPressed: () async {
                      final date = await showDatePicker(
                        context: dialogContext,
                        initialDate: DateTime.now().add(const Duration(days: 1)),
                        firstDate: DateTime.now(),
                        lastDate: DateTime.now().add(const Duration(days: 3650)),
                      );
                      if (date != null) {
                        setDialogState(() => dueDate = date);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Créer'),
            ),
          ],
        ),
      ),
    );

    final taskTitle = titleController.text.trim();
    final taskNotes = notesController.text.trim();
    titleController.dispose();
    notesController.dispose();

    if (confirmed != true || taskTitle.isEmpty) return;

    try {
      await TaskStore.instance.add(
        TaskItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          title: taskTitle,
          notes: taskNotes,
          createdAt: DateTime.now(),
          dueDate: dueDate,
          source: {
            'app': 'pyramidmail',
            'account': widget.account.email,
            'mailbox': widget.mailbox.path,
            'uid': header.uid,
            'messageId': header.getHeaderValue('message-id'),
            'subject': subjectOf(header),
            'from': senderEmail(header),
          },
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tâche créée')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible de créer la tâche : $error')),
        );
      }
    }
  }

  Widget _messageBody() {
    final message = _full;
    if (_error != null) {
      return ErrorView(message: _error!, onRetry: _load);
    }
    if (message == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final htmlSource = message.decodeTextHtmlPart();
    final hasHtml = htmlSource != null && htmlSource.trim().isNotEmpty;
    final plainText = message.decodeTextPlainPart() ?? '';
    final hasRemoteImages = hasHtml && RegExp(r'<img\b', caseSensitive: false).hasMatch(htmlSource);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(kRadius),
        ),
        child: Theme(
          data: ThemeData(useMaterial3: true, brightness: Brightness.light),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasRemoteImages) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F4F8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Row(
                      children: [
                        Icon(Icons.privacy_tip_outlined, size: 18),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Les images externes sont masquées pour protéger votre confidentialité.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              if (hasHtml)
                HtmlWidget(
                  _sanitizeHtml(htmlSource),
                  onTapUrl: (url) {
                    _openLink(url);
                    return true;
                  },
                )
              else
                SelectableText(
                  plainText.isEmpty ? 'Ce message ne contient pas de texte lisible.' : plainText,
                  style: const TextStyle(color: Colors.black87, height: 1.45),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final header = widget.header;
    final scheme = Theme.of(context).colorScheme;
    final sender = senderName(header);
    final date = header.decodeDate();

    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardColor(context),
            borderRadius: BorderRadius.circular(kRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subjectOf(header),
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  SenderAvatar(
                    seed: senderEmail(header).isEmpty ? sender : senderEmail(header),
                    label: sender,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sender,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          senderEmail(header),
                          style: TextStyle(color: scheme.outline, fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  if (date != null)
                    Text(
                      DateFormat('d MMM y, HH:mm', 'fr_FR').format(date.toLocal()),
                      style: TextStyle(color: scheme.outline, fontSize: 12),
                    ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: _reply,
                icon: const Icon(Icons.reply_rounded),
                label: const Text('Répondre'),
              ),
              FilledButton.tonalIcon(
                onPressed: _createTask,
                icon: const Icon(Icons.add_task_rounded),
                label: const Text('Créer une tâche'),
              ),
            ],
          ),
        ),
        Expanded(child: _messageBody()),
      ],
    );
  }
}
