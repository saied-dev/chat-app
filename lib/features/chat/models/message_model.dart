
enum MessageType {
  text,
  image,
  video,
  audio,
  voice,
  file;

  static MessageType fromString(String value) {
    return MessageType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => MessageType.text,
    );
  }
}


enum MessageSendStatus { sent, uploading, failed }

class Message {
  Message({
    required this.id,
    required this.roomId,
    required this.profileId,
    required this.createdAt,
    required this.isMine,
    this.content,
    this.type = MessageType.text,
    this.mediaPath,
    this.mediaThumbnailPath,
    this.fileName,
    this.fileSize,
    this.mimeType,
    this.durationSeconds,
    this.width,
    this.height,
    this.sendStatus = MessageSendStatus.sent,
    this.localFilePath,
    this.localThumbnailPath,
  });

  Message.fromMap({required Map<String, dynamic> map, required String myUserId})
    : id = map['id'] as String,
      roomId = map['room_id'] as String,
      profileId = map['profile_id'] as String,
      content = map['content'] as String?,
      createdAt = DateTime.parse(map['created_at'] as String).toLocal(),
      isMine = myUserId == map['profile_id'],
      type = MessageType.fromString((map['message_type'] as String?) ?? 'text'),
      mediaPath = map['media_path'] as String?,
      mediaThumbnailPath = map['media_thumbnail_path'] as String?,
      fileName = map['file_name'] as String?,
      fileSize = (map['file_size'] as num?)?.toInt(),
      mimeType = map['mime_type'] as String?,
      durationSeconds = (map['duration_seconds'] as num?)?.toInt(),
      width = (map['width'] as num?)?.toInt(),
      height = (map['height'] as num?)?.toInt(),
      sendStatus = MessageSendStatus.sent,
      localFilePath = null,
      localThumbnailPath = null;


  final String id;

  /// ID of the room the message belongs to.
  final String roomId;

  /// ID of the user who posted the message.
  final String profileId;

  /// Text content: full text for text messages, optional caption for
  /// media messages.
  final String? content;

  /// Date and time when the message was created.
  final DateTime createdAt;

  /// Whether the message was sent by the signed-in user.
  final bool isMine;

  /// What kind of payload this message carries.
  final MessageType type;

  /// Path inside the `chat-media` bucket, e.g. `roomId/messageId/photo.jpg`.
  final String? mediaPath;

  /// Path of a small poster-frame image for video messages.
  final String? mediaThumbnailPath;

  final String? fileName;
  final int? fileSize;
  final String? mimeType;
  final int? durationSeconds;
  final int? width;
  final int? height;

  /// Client-only: where this device is at in sending the message.
  final MessageSendStatus sendStatus;

  /// Client-only: local device path of the attachment, available
  /// immediately for messages sent from this device (used so the sender
  /// sees their own photo/video/voice note instantly, without waiting on
  /// a network round trip).
  final String? localFilePath;

  /// Client-only: local device path of a video's poster thumbnail, set
  /// while the message is still being sent from this device.
  final String? localThumbnailPath;

  bool get hasMedia => mediaPath != null || localFilePath != null;

  double? get aspectRatio => (width != null && height != null && height! > 0) ? width! / height! : null;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'profile_id': profileId,
      'room_id': roomId,
      'content': content,
      'message_type': type.name,
      'media_path': mediaPath,
      'media_thumbnail_path': mediaThumbnailPath,
      'file_name': fileName,
      'file_size': fileSize,
      'mime_type': mimeType,
      'duration_seconds': durationSeconds,
      'width': width,
      'height': height,
    };
  }

  Message copyWith({
    String? content,
    String? mediaPath,
    String? mediaThumbnailPath,
    MessageSendStatus? sendStatus,
    String? localFilePath,
    String? localThumbnailPath,
  }) {
    return Message(
      id: id,
      roomId: roomId,
      profileId: profileId,
      createdAt: createdAt,
      isMine: isMine,
      content: content ?? this.content,
      type: type,
      mediaPath: mediaPath ?? this.mediaPath,
      mediaThumbnailPath: mediaThumbnailPath ?? this.mediaThumbnailPath,
      fileName: fileName,
      fileSize: fileSize,
      mimeType: mimeType,
      durationSeconds: durationSeconds,
      width: width,
      height: height,
      sendStatus: sendStatus ?? this.sendStatus,
      localFilePath: localFilePath ?? this.localFilePath,
      localThumbnailPath: localThumbnailPath ?? this.localThumbnailPath,
    );
  }
}
