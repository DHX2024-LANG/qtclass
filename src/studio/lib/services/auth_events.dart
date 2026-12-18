import 'package:flutter/foundation.dart';

/// 管理员会话变更广播。
///
/// 侧栏身份入口与各页面共用同一份登录状态；登录或退出后递增版本号，
/// 监听方重新读取令牌并刷新各自的权限相关数据。
class AuthEvents {
  AuthEvents._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void bump() => revision.value++;
}
