import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:drift/drift.dart';

import 'app_database.dart';

extension ProfileLocalRow on Profile {
  LocalProfilesCompanion toLocalCompanion() {
    return LocalProfilesCompanion.insert(
      id: id,
      username: username,
      createdAt: createdAt,
      fullName: Value(fullName),
      avatarPath: Value(avatarPath),
      bio: Value(bio),
      status: Value(status),
      lastSeenAt: Value(lastSeenAt),
    );
  }
}

Profile profileFromLocalRow(LocalProfile row) {
  return Profile(
    id: row.id,
    username: row.username,
    createdAt: row.createdAt,
    fullName: row.fullName,
    avatarPath: row.avatarPath,
    bio: row.bio ?? '',
    status: row.status,
    lastSeenAt: row.lastSeenAt,
  );
}
