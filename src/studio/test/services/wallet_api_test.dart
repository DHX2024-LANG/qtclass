import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:qtclass_studio/services/wallet_api.dart';

WalletApi apiWith(MockClient client, {String? token = 'jwt-1'}) => WalletApi(
  client: client,
  baseUrl: 'http://gw/qtclass',
  tokenProvider: () async => token,
);

void main() {
  group('WalletApi', () {
    test('按 customer_id 查账户、流水与代金券并带 Bearer', () async {
      final seen = <String>[];
      final client = MockClient((req) async {
        seen.add(req.url.path);
        expect(req.headers['Authorization'], 'Bearer jwt-1');
        expect(req.url.queryParameters['customer_id'], 'sub-1');
        if (req.url.path.endsWith('/admin/wallet/transactions')) {
          return http.Response(
            jsonEncode({
              'transactions': [
                {
                  'id': 1,
                  'type': 'consume',
                  'amount': {'amount': 10000, 'currency': 'CNY'},
                  'balance_after': {'amount': 2000, 'currency': 'CNY'},
                  'created_at': '2026-12-19T00:00:00Z',
                },
              ],
            }),
            200,
          );
        }
        if (req.url.path.endsWith('/admin/wallet/vouchers')) {
          return http.Response(
            jsonEncode({
              'vouchers': [
                {
                  'id': 7,
                  'amount': {'amount': 10000, 'currency': 'CNY'},
                  'scope': 'all',
                  'status': 'issued',
                  'expires_at': '2026-12-31T00:00:00Z',
                  'channel': 'classroom-practice',
                },
              ],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({
            'id': 'acc_1',
            'customer_id': 'sub-1',
            'balance': {'amount': 12000, 'currency': 'CNY'},
          }),
          200,
        );
      });

      final overview = await apiWith(client).fetch('sub-1');
      expect(overview.balanceCents, 12000);
      expect(overview.vouchers.single.amountCents, 10000);
      expect(overview.vouchers.single.channel, 'classroom-practice');
      expect(overview.transactions.single.type, 'consume');
      expect(seen, contains('/qtclass/admin/wallet'));
      expect(seen, contains('/qtclass/admin/wallet/vouchers'));
    });

    test('发券请求体按 provider 契约组装', () async {
      late http.Request captured;
      final client = MockClient((req) async {
        captured = req;
        return http.Response(
          jsonEncode({'account_id': 'acc_1', 'batch_no': 'practice-1', 'count': 1}),
          200,
        );
      });
      final result = await apiWith(client).issueVoucher(
        customerId: 'sub-1',
        amountCents: 10000,
        scope: 'all',
        expiresAt: DateTime.utc(2026, 12, 31),
        batchNo: 'practice-1',
        channel: 'classroom-practice',
        bonusType: 'first_completion',
        sourceRef: 'delivery-1',
      );
      expect(result.batchNo, 'practice-1');
      expect(captured.url.path, '/qtclass/admin/wallet/vouchers');
      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['customer_id'], 'sub-1');
      expect(body['amount'], {'amount': 10000, 'currency': 'CNY'});
      expect(body['channel'], 'classroom-practice');
      expect(body['bonus_type'], 'first_completion');
      expect(body['source_ref'], 'delivery-1');
    });

    test('未登录抛 401，403 提示不是管理员', () async {
      final client = MockClient((_) async => http.Response('{"error":"admin required"}', 403));
      await expectLater(
        apiWith(client, token: null).fetch('sub-1'),
        throwsA(isA<WalletApiException>().having((e) => e.needsLogin, 'needsLogin', true)),
      );
      await expectLater(
        apiWith(client).fetch('sub-1'),
        throwsA(
          isA<WalletApiException>()
              .having((e) => e.needsAdmin, 'needsAdmin', true)
              .having((e) => e.message, 'message', contains('不是管理员')),
        ),
      );
    });
  });
}
