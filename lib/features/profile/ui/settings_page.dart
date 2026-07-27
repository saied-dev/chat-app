import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/services/local_media_store.dart';
import 'package:chat_app/core/services/media_cache_manager.dart';
import 'package:chat_app/core/services/presence_service.dart';
import 'package:chat_app/core/theme/app_colors.dart';
import 'package:chat_app/core/utils/file_utils.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/auth/ui/login_page.dart';
import 'package:chat_app/features/profile/cubit/profile_cubit.dart';
import 'package:chat_app/features/profile/ui/edit_profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  static Route<void> route() => MaterialPageRoute(builder: (_) => const SettingsPage());

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Log out?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Log Out', style: TextStyle(color: AppColors.danger)),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await PresenceService.instance.goOffline();
    await supabase.auth.signOut();
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(LoginPage.route(), (_) => false);
    }
  }

  Future<void> _clearCache(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Clear cache?'),
          content: const Text("Frees up space by removing cached previews. Files you've explicitly downloaded stay on your device."),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Clear')),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await clearAllMediaCaches();
    if (context.mounted) context.showSnackBar(message: 'Cache cleared');
  }

  Future<void> _clearAllLocalMedia(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete all downloaded media?'),
          content: const Text('Removes every photo, video, voice message, and file saved to this device. Nothing is deleted from the server.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
            ),
          ],
        );
      },
    );
    if (confirmed != true) return;
    await LocalMediaStore.instance.clearAll();
    if (context.mounted) context.showSnackBar(message: 'Downloaded media removed from this device');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          BlocBuilder<ProfilesCubit, ProfilesState>(
            builder: (context, state) {
              if (state is ProfilesLoaded) {
                return ListTile(
                  leading: UserAvatar(avatarPath: state.myProfile.avatarPath, initials: state.myProfile.initials, radius: 26),
                  title: Text(state.myProfile.displayName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('@${state.myProfile.username}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => EditProfilePage())),
                );
              }
              return Container();
            },
          ),
          const Divider(),
          const _SectionHeader('Appearance'),
          const RadioListTile<ThemeMode>(title: Text('Light'), secondary: Icon(Icons.light_mode_outlined), value: ThemeMode.light),
          const RadioListTile<ThemeMode>(title: Text('Dark'), secondary: Icon(Icons.dark_mode_outlined), value: ThemeMode.dark),
          const RadioListTile<ThemeMode>(title: Text('System default'), secondary: Icon(Icons.brightness_auto_outlined), value: ThemeMode.system),
          const Divider(),
          const _SectionHeader('Data and Storage'),
          const _StorageUsageTile(),
          ListTile(
            leading: const Icon(Icons.cleaning_services_outlined),
            title: const Text('Clear Cache'),
            subtitle: const Text('Removes cached previews, keeps your downloads'),
            onTap: () => _clearCache(context),
          ),
          ListTile(
            leading: const Icon(Icons.delete_sweep_outlined, color: AppColors.danger),
            title: const Text('Delete Downloaded Media', style: TextStyle(color: AppColors.danger)),
            onTap: () => _clearAllLocalMedia(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout_rounded, color: AppColors.danger),
            title: const Text('Log Out', style: TextStyle(color: AppColors.danger)),
            onTap: () => _logout(context),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: 0.3)),
    );
  }
}

class _StorageUsageTile extends StatefulWidget {
  const _StorageUsageTile();

  @override
  State<_StorageUsageTile> createState() => _StorageUsageTileState();
}

class _StorageUsageTileState extends State<_StorageUsageTile> {
  int? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bytes = await LocalMediaStore.instance.totalSizeBytes();
    if (mounted) setState(() => _bytes = bytes);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.storage_rounded),
      title: const Text('Local Storage Used'),
      trailing: Text(_bytes == null ? '…' : FileUtils.formatBytes(_bytes)),
    );
  }
}
