import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_state.dart';
import '../mail_service.dart';
import '../models.dart';
import '../providers.dart';
import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.provider});
  final MailProvider provider;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _user = TextEditingController();
  late final TextEditingController _imapHost;
  late final TextEditingController _imapPort;
  late final TextEditingController _smtpHost;
  late final TextEditingController _smtpPort;
  late bool _imapSsl;
  late bool _smtpSsl;
  bool _busy = false;
  bool _detecting = false;
  bool _obscure = true;
  String? _error;

  MailProvider get p => widget.provider;

  @override
  void initState() {
    super.initState();
    _imapHost = TextEditingController(text: p.imapHost);
    _imapPort = TextEditingController(text: p.imapPort.toString());
    _smtpHost = TextEditingController(text: p.smtpHost);
    _smtpPort = TextEditingController(text: p.smtpPort.toString());
    _imapSsl = p.imapSsl;
    _smtpSsl = p.smtpSsl;
  }

  @override
  void dispose() {
    for (final c in [_email, _password, _name, _user, _imapHost, _imapPort, _smtpHost, _smtpPort]) {
      c.dispose();
    }
    super.dispose();
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  InputDecoration _dec(String label, {Widget? suffix, String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        suffixIcon: suffix,
        filled: true,
        fillColor: cardColor(context),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      );

  AccountConfig _build() {
    final email = _email.text.trim();
    final display = _name.text.trim().isEmpty ? email.split('@').first : _name.text.trim();
    return AccountConfig(
      email: email,
      password: _password.text,
      displayName: display,
      username: _user.text,
      providerId: p.id,
      imapHost: _imapHost.text.trim(),
      imapPort: int.tryParse(_imapPort.text.trim()) ?? 993,
      imapSsl: _imapSsl,
      smtpHost: _smtpHost.text.trim(),
      smtpPort: int.tryParse(_smtpPort.text.trim()) ?? 465,
      smtpSsl: _smtpSsl,
    );
  }

  void _apply(AccountConfig c) {
    _imapHost.text = c.imapHost;
    _imapPort.text = c.imapPort.toString();
    _smtpHost.text = c.smtpHost;
    _smtpPort.text = c.smtpPort.toString();
    _user.text = c.username;
    _imapSsl = c.imapSsl;
    _smtpSsl = c.smtpSsl;
  }

  Future<void> _autodetect() async {
    final email = _email.text.trim();
    if (!_emailRe.hasMatch(email)) {
      setState(() => _error = 'Saisissez d’abord une adresse e-mail valide.');
      return;
    }
    setState(() {
      _detecting = true;
      _error = null;
    });
    try {
      final found = await MailService.autodetect(
          email: email, password: _password.text, displayName: _name.text.trim());
      if (!mounted) return;
      if (found == null) {
        setState(() => _error = 'Autodétection impossible pour ce domaine. Renseignez les serveurs à la main.');
      } else {
        setState(() => _apply(found));
      }
    } catch (e) {
      if (mounted) setState(() => _error = MailService.explain(e));
    } finally {
      if (mounted) setState(() => _detecting = false);
    }
  }

  Future<void> _connectGmail() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final identity = await GmailOAuthService.instance.signIn();
      final displayName = identity.displayName.isEmpty
          ? identity.email.split('@').first
          : identity.displayName;
      final account = AccountConfig(
        email: identity.email,
        password: '',
        displayName: displayName,
        username: identity.email,
        providerId: 'gmail',
        useOAuth: true,
        oauthRefreshToken: identity.refreshToken,
        imapHost: 'imap.gmail.com',
        imapPort: 993,
        imapSsl: true,
        smtpHost: 'smtp.gmail.com',
        smtpPort: 465,
        smtpSsl: true,
      );
      await MailService.testConnection(account);
      await AppState.instance.addAccount(account);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (mounted) setState(() => _error = MailService.explain(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }


  Future<void> _connectMicrosoft() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    var codeDialogOpen = false;
    try {
      final identity = await MicrosoftOAuthService.instance.signIn(
        onDeviceCode: (userCode, verificationUri) {
          if (!mounted) return;
          codeDialogOpen = true;
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Connexion Microsoft'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'La page Microsoft a été ouverte. Saisissez ce code pour autoriser StrasseMails :',
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: SelectableText(
                      userCode,
                      style: Theme.of(dialogContext).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('La connexion se terminera automatiquement après validation.'),
                ],
              ),
              actions: [
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: userCode));
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        const SnackBar(content: Text('Code copié')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copier le code'),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.parse(verificationUri),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Ouvrir Microsoft'),
                ),
              ],
            ),
          );
        },
      );

      if (codeDialogOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        codeDialogOpen = false;
      }
      final displayName = identity.displayName.isEmpty
          ? identity.email.split('@').first
          : identity.displayName;
      final account = AccountConfig(
        email: identity.email,
        password: '',
        displayName: displayName,
        username: identity.email,
        providerId: 'outlook',
        useOAuth: true,
        oauthRefreshToken: identity.refreshToken,
        imapHost: 'outlook.office365.com',
        imapPort: 993,
        imapSsl: true,
        smtpHost: 'smtp-mail.outlook.com',
        smtpPort: 587,
        smtpSsl: false,
      );

      AccountConfig? previousAccount;
      for (final savedAccount in AppState.instance.accounts) {
        if (savedAccount.email.toLowerCase() == account.email.toLowerCase()) {
          previousAccount = savedAccount;
          break;
        }
      }

      await AppState.instance.addAccount(account);
      try {
        await MailService.testConnection(account);
      } catch (_) {
        if (previousAccount != null) {
          await AppState.instance.addAccount(previousAccount);
        } else {
          await AppState.instance.removeAccount(account.email);
        }
        rethrow;
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (error) {
      if (codeDialogOpen && mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (mounted) setState(() => _error = MailService.explain(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    if (p.requiresOAuth) {
      setState(() => _error = 'Ce compte nécessite une connexion OAuth2, qui n’est pas encore disponible.');
      return;
    }
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (p.isManual && _imapHost.text.trim().isEmpty) {
        final found = await MailService.autodetect(
            email: _email.text.trim(), password: _password.text, displayName: _name.text.trim());
        if (found == null) {
          throw StrasseMailException('Autodétection impossible. Renseignez les serveurs IMAP/SMTP manuellement.');
        }
        if (mounted) setState(() => _apply(found));
      }
      final cfg = _build();
      if (cfg.imapHost.isEmpty || cfg.smtpHost.isEmpty) {
        throw StrasseMailException('Les serveurs IMAP et SMTP sont obligatoires.');
      }
      await MailService.testConnection(cfg);
      await AppState.instance.addAccount(cfg);
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = MailService.explain(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _security(String label, bool value, ValueChanged<bool> onChanged) {
    return Row(children: [
      Expanded(child: Text(label)),
      SegmentedButton<bool>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: true, label: Text('SSL/TLS')),
          ButtonSegment(value: false, label: Text('STARTTLS')),
        ],
        selected: {value},
        onSelectionChanged: (s) => setState(() => onChanged(s.first)),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(p.name)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Row(children: [
                CircleAvatar(radius: 26, backgroundColor: p.color, child: Icon(p.icon, color: Colors.white)),
                const SizedBox(width: 14),
                Expanded(child: Text(p.name, style: Theme.of(context).textTheme.titleLarge)),
              ]),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: scheme.primary.withOpacity(0.10), borderRadius: BorderRadius.circular(18)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.passwordHelp),
                  if (p.passwordUrl != null)
                    TextButton.icon(
                      onPressed: () => launchUrl(Uri.parse(p.passwordUrl!), mode: LaunchMode.externalApplication),
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: const Text('Ouvrir les instructions du fournisseur'),
                    ),
                ]),
              ),
              if (p.id == 'gmail') ...[
                const SizedBox(height: 12),
                if (Platform.isAndroid || Platform.isIOS || Platform.isWindows)
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _connectGmail,
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.account_circle_rounded),
                      label: const Text('Continuer avec Google'),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                    ),
                  )
                else
                  Text(
                    'La connexion Google intégrée est disponible sur Android, iOS et Windows. ',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                const SizedBox(height: 12),
                const Divider(),
                const Center(
                  child: Text('Connexion alternative avec un mot de passe d’application'),
                ),
                const SizedBox(height: 8),
              ],
              if (p.requiresOAuth) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Connectez-vous avec votre compte Microsoft. StrasseMails utilisera OAuth 2.0 pour accéder à Outlook par IMAP et SMTP. Aucun mot de passe Microsoft n’est demandé dans l’application.',
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _connectMicrosoft,
                          icon: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.account_circle_rounded),
                          label: const Text('Continuer avec Microsoft'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (!p.requiresOAuth) ...[
              const SizedBox(height: 16),
              TextFormField(
                controller: _name,
                textInputAction: TextInputAction.next,
                decoration: _dec('Nom affiché (facultatif)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                textInputAction: TextInputAction.next,
                decoration: _dec('Adresse e-mail'),
                validator: (v) => _emailRe.hasMatch((v ?? '').trim()) ? null : 'Adresse e-mail invalide',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autocorrect: false,
                enableSuggestions: false,
                decoration: _dec('Mot de passe ou mot de passe d’application',
                    suffix: IconButton(
                      icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    )),
                validator: (v) => (v == null || v.isEmpty) ? 'Mot de passe requis' : null,
                onFieldSubmitted: (_) => _busy ? null : _submit(),
              ),
              if (p.isManual) ...[
                const SizedBox(height: 20),
                OutlinedButton.icon(
                  onPressed: _detecting || _busy ? null : _autodetect,
                  icon: _detecting
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_fix_high_rounded),
                  label: const Text('Détecter les serveurs automatiquement'),
                ),
                const SizedBox(height: 16),
                Text('Réception (IMAP)', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(flex: 3, child: TextFormField(controller: _imapHost, decoration: _dec('Serveur IMAP', hint: 'imap.exemple.com'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextFormField(controller: _imapPort, keyboardType: TextInputType.number, decoration: _dec('Port'))),
                ]),
                const SizedBox(height: 8),
                _security('Sécurité', _imapSsl, (v) => _imapSsl = v),
                const SizedBox(height: 16),
                Text('Envoi (SMTP)', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(flex: 3, child: TextFormField(controller: _smtpHost, decoration: _dec('Serveur SMTP', hint: 'smtp.exemple.com'))),
                  const SizedBox(width: 8),
                  Expanded(child: TextFormField(controller: _smtpPort, keyboardType: TextInputType.number, decoration: _dec('Port'))),
                ]),
                const SizedBox(height: 8),
                _security('Sécurité', _smtpSsl, (v) => _smtpSsl = v),
                const SizedBox(height: 12),
                TextFormField(
                    controller: _user,
                    decoration: _dec('Identifiant (si différent de l’e-mail)')),
              ],
              ],
              if (_error != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: scheme.errorContainer, borderRadius: BorderRadius.circular(18)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.error_outline_rounded, color: scheme.onErrorContainer),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_error!, style: TextStyle(color: scheme.onErrorContainer))),
                  ]),
                ),
              ],
              if (!p.requiresOAuth) ...[
                const SizedBox(height: 20),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    onPressed: _busy ? null : _submit,
                    style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26))),
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Se connecter'),
                  ),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
