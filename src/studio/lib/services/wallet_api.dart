import 'dart:convert';

import 'package:http/http.dart' as http;

import 'auth_api.dart';
import 'provider_config.dart';

/// 学员账目视图（管理员按 customer_id 查询）。
class WalletOverview {
  const WalletOverview({
    required this.accountId,
    required this.customerId,
    required this.balanceCents,
    required this.vouchers,
    required this.transactions,
  });

  final String accountId;
  final String customerId;
  final int balanceCents;
  final List<WalletVoucher> vouchers;
  final List<WalletTransaction> transactions;
}

class WalletVoucher {
  const WalletVoucher({
    required this.id,
    required this.amountCents,
    required this.scope,
    required this.status,
    required this.expiresAt,
    this.channel,
    this.bonusType,
  });

  factory WalletVoucher.fromJson(Map<String, dynamic> json) => WalletVoucher(
    id: (json['id'] as num?)?.toInt() ?? 0,
    amountCents: _cents(json['amount']),
    scope: json['scope'] as String? ?? '',
    status: json['status'] as String? ?? '',
    expiresAt: json['expires_at'] as String? ?? '',
    channel: json['channel'] as String?,
    bonusType: json['bonus_type'] as String?,
  );

  final int id;
  final int amountCents;
  final String scope;
  final String status;
  final String expiresAt;
  final String? channel;
  final String? bonusType;
}

class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amountCents,
    required this.createdAt,
    this.orderId,
    this.note,
  });

  factory WalletTransaction.fromJson(Map<String, dynamic> json) =>
      WalletTransaction(
        id: (json['id'] as num?)?.toInt() ?? 0,
        type: json['type'] as String? ?? '',
        amountCents: _cents(json['amount']),
        createdAt: json['created_at'] as String? ?? '',
        orderId: json['order_id'] as String?,
        note: json['note'] as String?,
      );

  final int id;
  final String type;
  final int amountCents;
  final String createdAt;
  final String? orderId;
  final String? note;
}

class IssueVoucherResult {
  const IssueVoucherResult({required this.batchNo, required this.count});

  final String batchNo;
  final int count;
}

int _cents(Object? raw) {
  if (raw is num) return raw.toInt();
  if (raw is Map) return (raw['amount'] as num?)?.toInt() ?? 0;
  return 0;
}

class WalletApiException implements Exception {
  const WalletApiException(this.message, this.status);

  final String message;
  final int status;

  bool get needsAdmin => status == 403;
  bool get needsLogin => status == 401;

  @override
  String toString() => message;
}

/// 学员账目与运营发券数据源（provider 管理端代理，需管理员登录态）。
class WalletApi {
  WalletApi({
    http.Client? client,
    String? baseUrl,
    Future<String?> Function()? tokenProvider,
  }) : _client = client ?? http.Client(),
       _tokenProvider = tokenProvider ?? AuthApi.token,
       baseUrl = ProviderConfig.resolveBase(baseUrl);

  final http.Client _client;
  final Future<String?> Function() _tokenProvider;
  final String baseUrl;

  Future<Map<String, String>> _headers() async {
    final token = await _tokenProvider();
    if (token == null || token.isEmpty) {
      throw const WalletApiException('未登录：账目操作需要管理员账号', 401);
    }
    return {'Authorization': 'Bearer $token'};
  }

  Future<WalletOverview> fetch(String customerId) async {
    final id = customerId.trim();
    if (id.isEmpty) {
      throw const WalletApiException('请填写学员 customer_id', 400);
    }
    final headers = await _headers();
    final q = {'customer_id': id};
    final walletResp = await _client
        .get(ProviderConfig.uri('/admin/wallet', baseUrl: baseUrl, query: q), headers: headers)
        .timeout(const Duration(seconds: 20));
    _check(walletResp, '账户查询');

    final txResp = await _client
        .get(
          ProviderConfig.uri(
            '/admin/wallet/transactions',
            baseUrl: baseUrl,
            query: {...q, 'limit': '50'},
          ),
          headers: headers,
        )
        .timeout(const Duration(seconds: 20));
    _check(txResp, '流水查询');

    final voucherResp = await _client
        .get(
          ProviderConfig.uri('/admin/wallet/vouchers', baseUrl: baseUrl, query: q),
          headers: headers,
        )
        .timeout(const Duration(seconds: 20));
    _check(voucherResp, '代金券查询');

    final wallet = jsonDecode(utf8.decode(walletResp.bodyBytes)) as Map<String, dynamic>;
    final txBody = jsonDecode(utf8.decode(txResp.bodyBytes)) as Map<String, dynamic>;
    final voucherBody = jsonDecode(utf8.decode(voucherResp.bodyBytes)) as Map<String, dynamic>;

    return WalletOverview(
      accountId: wallet['id'] as String? ?? '',
      customerId: wallet['customer_id'] as String? ?? id,
      balanceCents: _cents(wallet['balance']),
      vouchers: [
        for (final item in voucherBody['vouchers'] as List<dynamic>? ?? const [])
          if (item is Map) WalletVoucher.fromJson(Map<String, dynamic>.from(item)),
      ],
      transactions: [
        for (final item in txBody['transactions'] as List<dynamic>? ?? const [])
          if (item is Map) WalletTransaction.fromJson(Map<String, dynamic>.from(item)),
      ],
    );
  }

  Future<IssueVoucherResult> issueVoucher({
    required String customerId,
    required int amountCents,
    required String scope,
    required DateTime expiresAt,
    required String batchNo,
    int count = 1,
    String? channel,
    String? bonusType,
    String? sourceRef,
    String? note,
  }) async {
    if (customerId.trim().isEmpty) {
      throw const WalletApiException('请填写学员 customer_id', 400);
    }
    if (amountCents <= 0) {
      throw const WalletApiException('代金券面值必须大于 0', 400);
    }
    if (batchNo.trim().isEmpty) {
      throw const WalletApiException('发放批次号必填（幂等键）', 400);
    }
    final headers = await _headers();
    final resp = await _client
        .post(
          ProviderConfig.uri('/admin/wallet/vouchers', baseUrl: baseUrl),
          headers: {...headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'customer_id': customerId.trim(),
            'amount': {'amount': amountCents, 'currency': 'CNY'},
            'scope': scope,
            'expires_at': expiresAt.toUtc().toIso8601String(),
            'count': count,
            'batch_no': batchNo.trim(),
            if (channel != null && channel.isNotEmpty) 'channel': channel,
            if (bonusType != null && bonusType.isNotEmpty) 'bonus_type': bonusType,
            if (sourceRef != null && sourceRef.isNotEmpty) 'source_ref': sourceRef,
            if (note != null && note.isNotEmpty) 'note': note,
          }),
        )
        .timeout(const Duration(seconds: 20));
    _check(resp, '发券');
    final body = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    return IssueVoucherResult(
      batchNo: body['batch_no'] as String? ?? batchNo.trim(),
      count: (body['count'] as num?)?.toInt() ?? count,
    );
  }

  void _check(http.Response resp, String action) {
    if (resp.statusCode == 401) {
      throw const WalletApiException('登录已失效，请重新登录', 401);
    }
    if (resp.statusCode == 403) {
      throw const WalletApiException('当前账号不是管理员，不能查看或发放账目', 403);
    }
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      String msg = '$action失败（HTTP ${resp.statusCode}）';
      try {
        final body = jsonDecode(utf8.decode(resp.bodyBytes));
        if (body is Map && body['error'] is String) {
          msg = '$action失败：${body['error']}';
        }
      } catch (_) {}
      throw WalletApiException(msg, resp.statusCode);
    }
  }
}
