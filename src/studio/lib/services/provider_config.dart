import 'package:flutter/foundation.dart' show kReleaseMode;

/// qtclass provider 的基址与路径拼装：单一落点。
///
/// `QTCLASS_API_BASE_URL` 注入优先；release 缺省生产网关，debug 缺省本地 provider。
/// 身份云登录（`QTCLASS_AUTH_API_URL`）是另一个基址，不走这里。
class ProviderConfig {
  const ProviderConfig._();

  static const String _fromEnv = String.fromEnvironment('QTCLASS_API_BASE_URL');

  static String get baseUrl {
    if (_fromEnv.isNotEmpty) return _fromEnv;
    // release 默认生产网关，避免 CI 变量缺失时回退 localhost（debug 开发默认本地）
    if (kReleaseMode) return 'https://api.quanttide.com/qtclass';
    return 'http://localhost:8080';
  }

  /// 去掉末尾 `/`；[override] 非空时优先。
  static String resolveBase(String? override) {
    final raw = (override != null && override.isNotEmpty) ? override : baseUrl;
    return raw.replaceFirst(RegExp(r'/$'), '');
  }

  /// 拼 provider 端点地址；[path] 可带或不带前导 `/`。
  static Uri uri(String path, {String? baseUrl, Map<String, String>? query}) {
    final base = resolveBase(baseUrl);
    final clean = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$base$clean');
    return query == null ? uri : uri.replace(queryParameters: query);
  }
}
