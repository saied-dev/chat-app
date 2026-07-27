class StorageBuckets {
  StorageBuckets._();

  static const chatMedia = 'chat-media';
  static const avatars = 'avatars';
}

class AppConfig {
  AppConfig._();

  static const signedUrlTtlSeconds = 3600;

  static const int maxAttachmentBytes = 100 * 1024 * 1024;

  static const int maxAvatarBytes = 5 * 1024 * 1024;

  static const roomPreviewStreamLimit = 50;
}
