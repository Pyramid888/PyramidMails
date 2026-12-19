class AccountConfig {
  AccountConfig({
    required this.email,
    required this.password,
    required this.displayName,
    required this.imapHost,
    required this.imapPort,
    required this.imapSsl,
    required this.smtpHost,
    required this.smtpPort,
    required this.smtpSsl,
    String? username,
    this.providerId = 'other',
    this.useOAuth = false,
    this.oauthRefreshToken = '',
  }) : username = (username == null || username.trim().isEmpty) ? email : username.trim();

  final String email;
  final String password;
  final String displayName;
  final String username;
  final String providerId;
  final bool useOAuth;
  final String oauthRefreshToken;
  final String imapHost;
  final int imapPort;
  final bool imapSsl;
  final String smtpHost;
  final int smtpPort;
  final bool smtpSsl;

  Map<String, dynamic> toJson() => {
        'email': email,
        'password': password,
        'displayName': displayName,
        'username': username,
        'providerId': providerId,
        'useOAuth': useOAuth,
        'oauthRefreshToken': oauthRefreshToken,
        'imapHost': imapHost,
        'imapPort': imapPort,
        'imapSsl': imapSsl,
        'smtpHost': smtpHost,
        'smtpPort': smtpPort,
        'smtpSsl': smtpSsl,
      };

  factory AccountConfig.fromJson(Map<String, dynamic> j) => AccountConfig(
        email: j['email'] as String,
        password: j['password'] as String,
        displayName: (j['displayName'] as String?) ?? '',
        username: j['username'] as String?,
        providerId: (j['providerId'] as String?) ?? 'other',
        useOAuth: (j['useOAuth'] as bool?) ?? false,
        oauthRefreshToken: (j['oauthRefreshToken'] as String?) ?? '',
        imapHost: j['imapHost'] as String,
        imapPort: j['imapPort'] as int,
        imapSsl: j['imapSsl'] as bool,
        smtpHost: j['smtpHost'] as String,
        smtpPort: j['smtpPort'] as int,
        smtpSsl: j['smtpSsl'] as bool,
      );
}

class TaskItem {
  TaskItem({
    required this.id,
    required this.title,
    required this.createdAt,
    this.notes = '',
    this.dueDate,
    this.done = false,
    this.source,
  });

  final String id;
  String title;
  String notes;
  final DateTime createdAt;
  DateTime? dueDate;
  bool done;

  final Map<String, dynamic>? source;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'dueDate': dueDate?.toIso8601String(),
        'done': done,
        'source': source,
      };

  factory TaskItem.fromJson(Map<String, dynamic> j) => TaskItem(
        id: j['id'] as String,
        title: j['title'] as String,
        notes: (j['notes'] as String?) ?? '',
        createdAt: DateTime.parse(j['createdAt'] as String),
        dueDate: j['dueDate'] == null ? null : DateTime.parse(j['dueDate'] as String),
        done: (j['done'] as bool?) ?? false,
        source: j['source'] == null ? null : Map<String, dynamic>.from(j['source'] as Map),
      );
}
