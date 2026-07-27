import 'dart:async';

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
    unawaited(_redirect());
  }

  Future<void> _redirect() async {


    try {
      final session = supabase.auth.currentSession;
      if (session == null) {
        Navigator.of(context).pushAndRemoveUntil(LoginPage.route(), (_) => false);
      } else {
        Navigator.of(context).pushAndRemoveUntil(ChatListPage.route(), (_) => false);
      }
    } catch (_) {
      if (!mounted) return;
      context.showErrorSnackBar(message: 'Error occurred during session refresh');
      Navigator.of(context).pushAndRemoveUntil(LoginPage.route(), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
