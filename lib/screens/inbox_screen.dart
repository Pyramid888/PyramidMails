import 'package:enough_mail/enough_mail.dart';
import 'package:flutter/material.dart';

import '../app_state.dart';
import '../mail_service.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'compose_screen.dart';
import 'message_reader.dart';
import 'provider_screen.dart';
import 'tasks_screen.dart';

String _boxName(Mailbox b) {
  if (b.isInbox) return 'Boîte de réception';
  if (b.isSent) return 'Envoyés';
  if (b.isDrafts) return 'Brouillons';
  if (b.isTrash) return 'Corbeille';
  if (b.isJunk) return 'Courrier indésirable';
  if (b.isArchive) return 'Archives';
  return b.name;
}

IconData _boxIcon(Mailbox b) {
  if (b.isInbox) return Icons.inbox_rounded;
  if (b.isSent) return Icons.send_rounded;
  if (b.isDrafts) return Icons.edit_note_rounded;
  if (b.isTrash) return Icons.delete_outline_rounded;
  if (b.isJunk) return Icons.report_gmailerrorred_rounded;
  if (b.isArchive) return Icons.archive_outlined;
  return Icons.folder_outlined;
}

class InboxScreen extends StatefulWidget {
  const InboxScreen({super.key, required this.account});
  final AccountConfig account;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _svc = MailService.instance;
  List<Mailbox> _boxes = [];
  Mailbox? _box;
  List<MimeMessage> _msgs = [];
  MimeMessage? _selected;
  bool _loading = true;
  String? _error;
  int _count = 30;
  bool _canMore = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _svc.connect(widget.account);
      final boxes = await _svc.listMailboxes();
      if (boxes.isEmpty) throw PyramidMailException('Aucun dossier trouvé sur ce compte.');
      if (!mounted) return;
      _boxes = boxes;
      _box = boxes.firstWhere((b) => b.isInbox, orElse: () => boxes.first);
      await _loadMessages();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = MailService.explain(e);
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMessages() async {
    final box = _box;
    if (box == null) return;
    try {
      final m = await _svc.fetchHeaders(box, count: _count);
      if (!mounted) return;
      setState(() {
        _msgs = m;
        _loading = false;
        _error = null;
        _canMore = m.length >= _count;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = MailService.explain(e);
      setState(() {
        _loading = false;
        if (_msgs.isEmpty) _error = msg;
      });
      if (_msgs.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _selectBox(Mailbox b) async {
    setState(() {
      _box = b;
      _msgs = [];
      _selected = null;
      _loading = true;
      _error = null;
      _count = 30;
    });
    await _loadMessages();
  }

  Future<void> _loadMore() async {
    setState(() => _count += 30);
    await _loadMessages();
  }

  Future<void> _openMessage(MimeMessage m, bool wide) async {
    if (wide) {
      setState(() => _selected = m);
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(),
        body: SafeArea(
          child: MessageReader(account: widget.account, mailbox: _box!, header: m),
        ),
      ),
    ));
    if (mounted) setState(() {});
  }

  Future<void> _compose() async {
    final sent = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => ComposeScreen(account: widget.account)));
    if (sent == true && (_box?.isSent ?? false)) _loadMessages();
  }

  Widget _drawer() {
    final state = AppState.instance;
    return Drawer(
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(right: Radius.circular(28))),
      child: SafeArea(
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(children: [
              Icon(Icons.change_history_rounded, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Text(kAppName, style: Theme.of(context).textTheme.titleLarge),
            ]),
          ),
          const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text('Comptes', style: TextStyle(fontWeight: FontWeight.w600))),
          for (final a in state.accounts)
            ListTile(
              leading: SenderAvatar(seed: a.email, label: a.displayName.isEmpty ? a.email : a.displayName, radius: 18),
              title: Text(a.displayName.isEmpty ? a.email : a.displayName, overflow: TextOverflow.ellipsis),
              subtitle: Text(a.email, overflow: TextOverflow.ellipsis),
              selected: a.email == widget.account.email,
              onTap: () {
                Navigator.of(context).pop();
                if (a.email != widget.account.email) state.setActive(a.email);
              },
            ),
          ListTile(
            leading: const Icon(Icons.add_circle_outline_rounded),
            title: const Text('Ajouter un compte'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProviderScreen()));
            },
          ),
          const Divider(indent: 16, endIndent: 16),
          for (final b in _boxes)
            ListTile(
              leading: Icon(_boxIcon(b)),
              title: Text(_boxName(b)),
              selected: _box?.path == b.path,
              onTap: () {
                Navigator.of(context).pop();
                _selectBox(b);
              },
            ),
          const Divider(indent: 16, endIndent: 16),
          ListTile(
            leading: const Icon(Icons.task_alt_rounded),
            title: const Text('Tâches'),
            onTap: () {
              Navigator.of(context).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TasksScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.logout_rounded),
            title: const Text('Retirer ce compte'),
            onTap: () async {
              Navigator.of(context).pop();
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Retirer ce compte ?'),
                  content: Text('${widget.account.email} sera supprimé de cet appareil (vos e-mails restent chez le fournisseur).'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retirer')),
                  ],
                ),
              );
              if (ok == true) {
                await MailService.instance.close();
                await state.removeAccount(widget.account.email);
              }
            },
          ),
        ]),
      ),
    );
  }

  Widget _list(bool wide) {
    final title = _box == null ? kAppName : _boxName(_box!);
    return RefreshIndicator(
      onRefresh: _loadMessages,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverAppBar.large(
            title: Text(title),
            actions: [
              IconButton(
                  tooltip: 'Actualiser',
                  onPressed: _loading ? null : () {
                        setState(() => _loading = _msgs.isEmpty);
                        _loadMessages();
                      },
                  icon: const Icon(Icons.refresh_rounded)),
              if (wide)
                IconButton(
                    tooltip: 'Nouveau message',
                    onPressed: _compose,
                    icon: const Icon(Icons.edit_outlined)),
              const SizedBox(width: 4),
            ],
          ),
          if (_loading && _msgs.isEmpty)
            const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
          else if (_error != null && _msgs.isEmpty)
            SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(message: _error!, onRetry: _box == null ? _bootstrap : _loadMessages))
          else if (_msgs.isEmpty)
            const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('Aucun message')))
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    if (i == _msgs.length) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Center(
                            child: TextButton(onPressed: _loadMore, child: const Text('Charger plus de messages'))),
                      );
                    }
                    final m = _msgs[i];
                    return _MessageTile(
                      message: m,
                      selected: wide && identical(_selected, m),
                      onTap: () => _openMessage(m, wide),
                    );
                  },
                  childCount: _msgs.length + (_canMore ? 1 : 0),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _readerPane() {
    final m = _selected;
    if (m == null || _box == null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.mark_email_unread_outlined, size: 56, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          const Text('Sélectionnez un message pour le lire'),
        ]),
      );
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: MessageReader(
          key: ValueKey('${_box!.path}-${m.uid ?? m.sequenceId}'),
          account: widget.account,
          mailbox: _box!,
          header: m,
          onChanged: () {
            if (mounted) setState(() {});
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final wide = cons.maxWidth >= 900;
      final leftWidth = (cons.maxWidth * 0.36).clamp(360.0, 460.0).toDouble();
      return Scaffold(
        drawer: _drawer(),
        floatingActionButton: wide
            ? null
            : FloatingActionButton(
                onPressed: _compose,
                tooltip: 'Nouveau message',
                child: const Icon(Icons.edit_outlined),
              ),
        body: wide
            ? Row(children: [
                SizedBox(width: leftWidth, child: _list(true)),
                const VerticalDivider(width: 1),
                Expanded(child: _readerPane()),
              ])
            : _list(false),
      );
    });
  }
}

class _MessageTile extends StatelessWidget {
  const _MessageTile({required this.message, required this.selected, required this.onTap});
  final MimeMessage message;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = !message.isSeen;
    final name = senderName(message);
    final weight = unread ? FontWeight.w700 : FontWeight.w400;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: selected ? scheme.primary.withOpacity(0.14) : cardColor(context),
        borderRadius: BorderRadius.circular(kRadius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SenderAvatar(seed: senderEmail(message).isEmpty ? name : senderEmail(message), label: name),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                        child: Text(name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: weight, fontSize: 16))),
                    const SizedBox(width: 8),
                    Text(formatMailDate(message.decodeDate()),
                        style: TextStyle(
                            fontSize: 12,
                            color: unread ? scheme.primary : scheme.outline,
                            fontWeight: unread ? FontWeight.w600 : FontWeight.w400)),
                  ]),
                  const SizedBox(height: 2),
                  Row(children: [
                    Expanded(
                        child: Text(subjectOf(message),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: unread ? FontWeight.w600 : FontWeight.w400))),
                    if (unread)
                      Container(
                          margin: const EdgeInsets.only(left: 8),
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle)),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
