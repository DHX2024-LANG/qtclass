import 'package:flutter/material.dart';

import '../../screens/login_screen.dart';
import '../../services/auth_api.dart';
import '../../services/auth_events.dart';
import '../../theme/studio_theme.dart';

/// 管理员身份入口：未登录给“管理员登录”，已登录给“管理员 / 退出登录”。
///
/// 登录状态经 [AuthEvents] 在各页面共享；登录页以全屏路由打开，不带工作台侧栏。
class AccountEntry extends StatefulWidget {
  const AccountEntry({super.key, this.compact = false});

  /// 窄屏紧凑导航下只显示图标与短标签。
  final bool compact;

  @override
  State<AccountEntry> createState() => _AccountEntryState();
}

class _AccountEntryState extends State<AccountEntry> {
  bool _loggedIn = false;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    AuthEvents.revision.addListener(_refresh);
    _refresh();
  }

  @override
  void dispose() {
    AuthEvents.revision.removeListener(_refresh);
    super.dispose();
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
    final ok = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (ok == true) await _refresh();
  }

  Future<void> _logout() async {
    await AuthApi.clearToken();
    if (!mounted) return;
    setState(() => _loggedIn = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox(height: 32);
    if (_loggedIn) {
      if (widget.compact) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.admin_panel_settings_outlined, size: 18),
            TextButton(
              onPressed: _logout,
              style: TextButton.styleFrom(
                foregroundColor: StudioColors.muted,
                padding: EdgeInsets.zero,
                minimumSize: const Size(64, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('退出', style: TextStyle(fontSize: 11)),
            ),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 18,
                  color: StudioColors.muted,
                ),
                SizedBox(width: 6),
                Text(
                  '管理员',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: StudioColors.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            onPressed: _logout,
            style: TextButton.styleFrom(
              foregroundColor: StudioColors.muted,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            icon: const Icon(Icons.logout, size: 16),
            label: const Text('退出登录', style: TextStyle(fontSize: 12)),
          ),
        ],
      );
    }
    if (widget.compact) {
      return Tooltip(
        message: '管理员登录',
        child: TextButton(
          onPressed: _login,
          style: TextButton.styleFrom(
            foregroundColor: StudioColors.muted,
            padding: EdgeInsets.zero,
            minimumSize: const Size(64, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.login, size: 18),
              Text('登录', style: TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );
    }
    return TextButton.icon(
      onPressed: _login,
      style: TextButton.styleFrom(
        foregroundColor: StudioColors.muted,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      icon: const Icon(Icons.login, size: 16),
      label: const Text('管理员登录', style: TextStyle(fontSize: 13)),
    );
  }
}
