import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/services/media_picker_service.dart';
import 'package:chat_app/core/services/storage_service.dart';
import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/core/widgets/media_progress_ring.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const EditProfilePage());

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late final TextEditingController _fullNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _bioController;

  bool _isSaving = false;
  bool _isUploadingAvatar = false;
  double _avatarProgress = 0;

  @override
  void initState() {
    super.initState();
    final me = context.read<ProfilesCubit>().me;
    _fullNameController = TextEditingController(text: me?.fullName ?? '');
    _usernameController = TextEditingController(text: me?.username ?? '');
    _bioController = TextEditingController(text: me?.bio ?? '');
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    final hasAvatar = (context.read<ProfilesCubit>().me?.avatarPath ?? '').isNotEmpty;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose Photo'),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take Photo'),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              if (hasAvatar)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
                  title: const Text('Remove Photo', style: TextStyle(color: AppColors.danger)),
                  onTap: () => Navigator.of(sheetContext).pop('remove'),
                ),
            ],
          ),
        );
      },
    );
    if (choice == null || !mounted) return;

    if (choice == 'remove') {
      await context.read<ProfilesCubit>().updateMyProfile(avatarPath: '');
      return;
    }

    final source = choice == 'camera' ? ImageSource.camera : ImageSource.gallery;
    final media = await MediaPickerService.instance.pickImage(source: source);
    if (media == null || !mounted) return;

    setState(() {
      _isUploadingAvatar = true;
      _avatarProgress = 0;
    });
    try {
      final ext = FileUtils.extensionOf(media.fileName).toLowerCase();
      final path = await StorageService.instance.uploadAvatar(
        userId: myUserId,
        file: media.file,
        extension: ext.isEmpty ? 'jpg' : ext,
        onProgress: (p) {
          if (mounted) setState(() => _avatarProgress = p);
        },
      );
      if (mounted) await context.read<ProfilesCubit>().updateMyProfile(avatarPath: path);
    } catch (_) {
      if (mounted) context.showErrorSnackBar(message: 'Failed to upload photo');
    } finally {
      if (mounted) setState(() => _isUploadingAvatar = false);
    }
  }

  Future<void> _save() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty) {
      context.showErrorSnackBar(message: 'Username cannot be empty');
      return;
    }
    setState(() => _isSaving = true);
    try {
      await context.read<ProfilesCubit>().updateMyProfile(
        fullName: _fullNameController.text.trim(),
        username: username,
        bio: _bioController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) context.showErrorSnackBar(message: 'Could not save — that username may already be taken');
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = context.watch<ProfilesCubit>().me;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Done'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickAvatar,
              child: SizedBox(
                width: 108,
                height: 108,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    UserAvatar(avatarPath: me?.avatarPath, initials: me?.initials ?? '?', radius: 52),
                    if (_isUploadingAvatar)
                      MediaProgressRing(phase: MediaTransferPhase.transferring, progress: _avatarProgress, size: 104)
                    else
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 30),
          TextField(
            controller: _fullNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline_rounded)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _usernameController,
            decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email_rounded)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _bioController,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Bio', prefixIcon: Icon(Icons.info_outline_rounded), alignLabelWithHint: true),
          ),
        ],
      ),
    );
  }
}
