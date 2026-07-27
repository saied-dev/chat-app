import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/core/widgets/user_avatar.dart';
import 'package:chat_app/features/chat/cubit/room_cubit.dart';
import 'package:chat_app/features/profile/models/profile_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class NewChatPage extends StatefulWidget {
  const NewChatPage({super.key});

  static Route<String?> route() {
    return MaterialPageRoute(builder: (_) => const NewChatPage());
  }

  @override
  State<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends State<NewChatPage> {
  final _searchController = TextEditingController();
  List<Profile> _all = [];
  List<Profile> _filtered = [];
  bool _isLoading = true;
  bool _creatingFor = false;

  @override
  void initState() {
    super.initState();
    _load();
    _searchController.addListener(_applyFilter);
  }

  Future<void> _load() async {
    try {
      final data = await supabase.from('profiles').select().not('id', 'eq', myUserId).order('username');
      _all = (data as List).map((m) => Profile.fromMap(m as Map<String, dynamic>)).toList();
      _filtered = _all;
    } catch (_) {
      _all = [];
      _filtered = [];
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _applyFilter() {
    final query = _searchController.text.trim().toLowerCase();
    setState(() {
      _filtered = query.isEmpty
          ? _all
          : _all.where((p) => p.displayName.toLowerCase().contains(query) || p.username.toLowerCase().contains(query)).toList();
    });
  }

  Future<void> _select(Profile profile) async {
    if (_creatingFor) return;
    setState(() => _creatingFor = true);
    try {
      final roomId = await context.read<RoomCubit>().createRoom(profile.id);
      if (mounted) Navigator.of(context).pop(roomId);
    } catch (_) {
      if (mounted) {
        context.showErrorSnackBar(message: unexpectedErrorMessage);
        setState(() => _creatingFor = false);
      }
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('New Chat'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(58),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              controller: _searchController,
              decoration: const InputDecoration(hintText: 'Search users', prefixIcon: Icon(Icons.search_rounded, size: 20), isDense: true),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _filtered.isEmpty
          ? const Center(child: Text('No users found'))
          : ListView.builder(
              itemCount: _filtered.length,
              itemBuilder: (context, index) {
                final profile = _filtered[index];
                return ListTile(
                  leading: UserAvatar(avatarPath: profile.avatarPath, initials: profile.initials),
                  title: Text(profile.displayName),
                  subtitle: Text('@${profile.username}'),
                  onTap: () => _select(profile),
                );
              },
            ),
    );
  }
}
