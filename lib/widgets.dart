import 'package:enough_mail/enough_mail.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

const List<Color> _palette = [
  Color(0xFF3E91FF), Color(0xFF26A69A), Color(0xFFEF6C57), Color(0xFF8E6CEF), Color(0xFFF2A33A),
  Color(0xFFE5598B), Color(0xFF4CAF7A), Color(0xFF5C6BC0), Color(0xFF29A8C7), Color(0xFFB0793B),
];

Color colorForSeed(String seed) {
  var h = 0;
  for (final c in seed.toLowerCase().codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _palette[h % _palette.length];
}

class SenderAvatar extends StatelessWidget {
  const SenderAvatar({super.key, required this.seed, required this.label, this.radius = 22});
  final String seed;
  final String label;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final trimmed = label.trim();
    final initial = trimmed.isEmpty ? '?' : String.fromCharCode(trimmed.runes.first).toUpperCase();
    return CircleAvatar(
      radius: radius,
      backgroundColor: colorForSeed(seed),
      child: Text(initial,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: radius * 0.85)),
    );
  }
}

MailAddress? firstFrom(MimeMessage m) {
  final f = m.from;
  return (f == null || f.isEmpty) ? null : f.first;
}

String senderName(MimeMessage m) {
  final a = firstFrom(m);
  if (a == null) return 'Expéditeur inconnu';
  final n = a.personalName;
  return (n != null && n.trim().isNotEmpty) ? n.trim() : a.email;
}

String senderEmail(MimeMessage m) => firstFrom(m)?.email ?? '';

String subjectOf(MimeMessage m) {
  final s = m.decodeSubject();
  return (s == null || s.trim().isEmpty) ? '(Sans objet)' : s.trim();
}

String formatMailDate(DateTime? d) {
  if (d == null) return '';
  final l = d.toLocal();
  final now = DateTime.now();
  if (l.year == now.year && l.month == now.month && l.day == now.day) {
    return DateFormat.Hm('fr_FR').format(l);
  }
  if (l.year == now.year) return DateFormat('d MMM', 'fr_FR').format(l);
  return DateFormat('dd/MM/yy', 'fr_FR').format(l);
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.cloud_off_rounded, size: 48, color: Theme.of(context).colorScheme.outline),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          FilledButton.tonalIcon(
              onPressed: onRetry, icon: const Icon(Icons.refresh_rounded), label: const Text('Réessayer')),
        ]),
      ),
    );
  }
}
