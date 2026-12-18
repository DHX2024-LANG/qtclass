import 'package:flutter/material.dart';

import '../../screens/login_screen.dart';
import '../../services/auth_api.dart';

/// 管理员账号入口：未登录给「管理员登录」，已登录给「退出登录」。
///
/// 班级写回与报名后台都要身份云 `role=admin`；入口放在首页顶栏与工作台
/// 侧栏，不让用户只有撞到 401 才知道能登录。
class AccountEntry extends StatefulWidget {
  const AccountEntry({super.key});

  @override
  State<AccountEntry> createState() => _AccountEntryState();
}

class _AccountEntryState extends State<AccountEntry> {
  bool _loggedIn = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final ok = await AuthApi.hasToken();
      if (!mounted) return;
      setState(() {
        _loggedIn = ok;
        _ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _ready = true);
    }
  }

  Future<void> _login() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (ok == true) await _refresh();
  }

  Future<void> _logout() async {
    await AuthApi.clearToken();
    if (!mounted) return;
    setState(() => _loggedIn = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox(width: 24, height: 24);
    final style = TextButton.styleFrom(
      visualDensity: VisualDensity.compact,
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    if (_loggedIn) {
      return TextButton.icon(
        onPressed: _logout,
        style: style,
        icon: const Icon(Icons.logout, size: 18),
        label: const Text('退出登录'),
      );
    }
    return TextButton.icon(
      onPressed: _login,
      style: style,
      icon: const Icon(Icons.login, size: 18),
      label: const Text('管理员登录'),
    );
  }
}
