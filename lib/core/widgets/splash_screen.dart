import 'package:chat_app/core/constants/constants.dart';
import 'package:chat_app/features/auth/ui/login_page.dart';
import 'package:chat_app/features/chat/ui/chat_list_page.dart';
import 'package:flutter/material.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
  }

  Widget? _redirect() {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) {
        return LoginPage();
      } else {
        return ChatListPage();
      }
    } catch (_) {
      context.showErrorSnackBar(message: 'Error occurred during session refresh');
    }
    return LoginPage();
  }

  @override
  Widget build(BuildContext context) {
    return _redirect() ?? const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
