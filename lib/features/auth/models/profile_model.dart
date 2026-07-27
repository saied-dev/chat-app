class Profile {
  Profile({
    required this.id,
    required this.username,
    required this.createdAt,
    this.fullName,
    this.avatarPath,
    this.bio = '',
    this.status = 'offline',
    DateTime? lastSeenAt,
  }) : lastSeenAt = lastSeenAt ?? createdAt;

  Profile.fromMap(Map<String, dynamic> map)
    : id = map['id'] as String,
      username = map['username'] as String,
      fullName = map['full_name'] as String?,
      avatarPath = map['avatar_path'] as String?,
      bio = (map['bio'] as String?) ?? '',
      status = (map['status'] as String?) ?? 'offline',
      lastSeenAt = map['last_seen_at'] != null ? DateTime.parse(map['last_seen_at'] as String).toLocal() : DateTime.now(),
      createdAt = DateTime.parse(map['created_at'] as String).toLocal();

  /// User ID of the profile (matches `auth.users.id`).
  final String id;

  /// Username of the profile, e.g. `@jacob_d`.
  final String username;

  /// Optional display name, shown above the username where relevant.
  final String? fullName;

  /// Path of the avatar file inside the `avatars` storage bucket.
  /// `null` when the user hasn't set one yet.
  final String? avatarPath;

  /// Short "about" text.
  final String bio;

  /// `'online'` or `'offline'`.
  final String status;

  /// When the user was last seen online.
  final DateTime lastSeenAt;

  /// Date and time when the profile was created.
  final DateTime createdAt;

  bool get isOnline => status == 'online';

  /// What to show as the display name: full name if set, otherwise
  /// the username.
  String get displayName => (fullName != null && fullName!.trim().isNotEmpty) ? fullName! : username;

  /// Two-letter initials used as an avatar fallback.
  String get initials {
    final base = displayName.trim();
    if (base.isEmpty) return '?';
    final parts = base.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return base.substring(0, base.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  Profile copyWith({
    String? username,
    String? fullName,
    String? avatarPath,
    String? bio,
    String? status,
    DateTime? lastSeenAt,
  }) {
    return Profile(
      id: id,
      username: username ?? this.username,
      createdAt: createdAt,
      fullName: fullName ?? this.fullName,
      avatarPath: avatarPath ?? this.avatarPath,
      bio: bio ?? this.bio,
      status: status ?? this.status,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }
}
