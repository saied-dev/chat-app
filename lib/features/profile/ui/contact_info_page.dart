import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/media_fetch_controller.dart';
import 'package:chat_app/core/utils/formatters.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/auth/models/profile_model.dart';
import 'package:chat_app/features/chat/models/message_model.dart';
import 'package:chat_app/features/chat/ui/media_viewer_page.dart';
import 'package:flutter/material.dart';

class ContactInfoPage extends StatelessWidget {
  const ContactInfoPage({required this.profile, super.key, this.roomId});

  final Profile profile;
  final String? roomId;

  static Route<void> route({required Profile profile, String? roomId}) {
    return MaterialPageRoute(builder: (_) => ContactInfoPage(profile: profile, roomId: roomId));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Info')),
      body: ListView(
        children: [
          const SizedBox(height: 12),
          Center(
            child: Column(
              children: [
                UserAvatar(avatarPath: profile.avatarPath, initials: profile.initials, radius: 56),
                const SizedBox(height: 14),
                Text(profile.displayName, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  profile.isOnline ? 'online' : formatLastSeen(profile.lastSeenAt),
                  style: theme.textTheme.bodyMedium?.copyWith(color: profile.isOnline ? theme.colorScheme.primary : null),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _InfoCard(
            children: [
              ListTile(
                leading: const Icon(Icons.alternate_email_rounded),
                title: Text('@${profile.username}'),
                subtitle: const Text('Username'),
              ),
              if (profile.bio.trim().isNotEmpty)
                ListTile(leading: const Icon(Icons.info_outline_rounded), title: Text(profile.bio), subtitle: const Text('Bio')),
            ],
          ),
          const SizedBox(height: 12),
          _InfoCard(
            children: [
              ListTile(
                leading: Icon(Icons.chat_bubble_outline_rounded, color: theme.colorScheme.primary),
                title: Text('Send Message', style: TextStyle(color: theme.colorScheme.primary)),
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          if (roomId != null) ...[const SizedBox(height: 12), _SharedPhotosSection(roomId: roomId!)],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _SharedPhotosSection extends StatefulWidget {
  const _SharedPhotosSection({required this.roomId});
  final String roomId;

  @override
  State<_SharedPhotosSection> createState() => _SharedPhotosSectionState();
}

class _SharedPhotosSectionState extends State<_SharedPhotosSection> {
  List<Message> _photos = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await supabase
          .from('messages')
          .select()
          .eq('room_id', widget.roomId)
          .eq('message_type', 'image')
          .order('created_at', ascending: false)
          .limit(30);
      _photos = (data as List)
          .map((row) => Message.fromMap(map: row as Map<String, dynamic>, myUserId: myUserId))
          .toList();
    } catch (_) {
      _photos = [];
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading || _photos.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Shared Photos', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _photos.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 4, mainAxisSpacing: 4),
                itemBuilder: (context, index) => _PhotoTile(message: _photos[index]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatefulWidget {
  const _PhotoTile({required this.message});
  final Message message;

  @override
  State<_PhotoTile> createState() => _PhotoTileState();
}

class _PhotoTileState extends State<_PhotoTile> {
  late final MediaFetchController _controller;

  @override
  void initState() {
    super.initState();
    _controller = MediaFetchController(
      messageId: widget.message.id,
      storagePath: widget.message.mediaPath!,
      fileName: widget.message.fileName ?? 'photo.jpg',
      type: MessageType.image,
      cacheManager: ChatImageCacheManager(),
    )..addListener(_onUpdate);
    _controller.ensureLocal(auto: true);
  }

  void _onUpdate() => setState(() {});

  @override
  void dispose() {
    _controller.removeListener(_onUpdate);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final file = _controller.file;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: GestureDetector(
        onTap: file == null ? null : () => Navigator.of(context).push(MediaViewerPage.route(imageFile: file, heroTag: widget.message.id)),
        child: file != null
            ? Image.file(file, fit: BoxFit.cover)
            : Container(color: Theme.of(context).colorScheme.surfaceContainerHighest),
      ),
    );
  }
}
