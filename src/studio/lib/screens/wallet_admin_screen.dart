import 'package:flutter/material.dart';

import '../services/wallet_api.dart';
import '../theme/studio_theme.dart';
import '../widgets/common/state_views.dart';
import '../widgets/common/status_tag.dart';
import '../widgets/common/studio_page.dart';

/// 工作台 · 账目 — 按学员查看余额/代金券/流水，并为实践交付验收发代金券。
class WalletAdminScreen extends StatefulWidget {
  const WalletAdminScreen({super.key, this.walletApi});

  final WalletApi? walletApi;

  @override
  State<WalletAdminScreen> createState() => _WalletAdminScreenState();
}

class _WalletAdminScreenState extends State<WalletAdminScreen> {
  late final WalletApi _api = widget.walletApi ?? WalletApi();

  final _customer = TextEditingController();
  final _amount = TextEditingController();
  final _batch = TextEditingController();
  final _sourceRef = TextEditingController();
  final _bonusType = TextEditingController();

  String _scope = 'all';
  WalletOverview? _overview;
  String? _error;
  String? _message;
  bool _loading = false;
  bool _issuing = false;

  @override
  void dispose() {
    _customer.dispose();
    _amount.dispose();
    _batch.dispose();
    _sourceRef.dispose();
    _bonusType.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final id = _customer.text.trim();
    if (id.isEmpty) {
      setState(() => _error = '请填写学员 customer_id');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    try {
      final overview = await _api.fetch(id);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _loading = false;
      });
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _overview = null;
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _overview = null;
        _error = '账目加载失败，请稍后重试';
        _loading = false;
      });
    }
  }

  Future<void> _issue() async {
    final customerId = _customer.text.trim();
    final cents = _parseYuan(_amount.text);
    if (customerId.isEmpty) {
      setState(() => _error = '请填写学员 customer_id');
      return;
    }
    if (cents == null || cents <= 0) {
      setState(() => _error = '请输入正确的代金券面值（元）');
      return;
    }
    final batchNo = _batch.text.trim().isEmpty
        ? 'practice-${DateTime.now().millisecondsSinceEpoch}'
        : _batch.text.trim();
    setState(() {
      _issuing = true;
      _error = null;
      _message = null;
    });
    try {
      final result = await _api.issueVoucher(
        customerId: customerId,
        amountCents: cents,
        scope: _scope,
        expiresAt: DateTime.now().add(const Duration(days: 30)),
        batchNo: batchNo,
        channel: 'classroom-practice',
        bonusType: _bonusType.text.trim().isEmpty ? null : _bonusType.text.trim(),
        sourceRef: _sourceRef.text.trim().isEmpty ? null : _sourceRef.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _message = '代金券已发放（批次 ${result.batchNo}，${result.count} 张）';
        _issuing = false;
      });
      await _load();
    } on WalletApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _issuing = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = '发券失败，请稍后重试';
        _issuing = false;
      });
    }
  }

  int? _parseYuan(String text) {
    final raw = text.trim();
    if (raw.isEmpty) return null;
    final value = double.tryParse(raw);
    if (value == null || value < 0) return null;
    return (value * 100).round();
  }

  String _money(int cents) => '¥${(cents / 100).toStringAsFixed(2)}';

  @override
  Widget build(BuildContext context) {
    return StudioPage(
      title: '账目',
      description: '查看学员余额、代金券与消费流水，并按实践交付验收发代金券',
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customer,
                decoration: const InputDecoration(
                  labelText: '学员 customer_id（身份云 sub）',
                  hintText: '例如 user-001',
                ),
                onSubmitted: (_) => _load(),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _loading ? null : _load,
              child: Text(_loading ? '加载中…' : '查询账目'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_message!, style: const TextStyle(color: StudioColors.brand)),
          ),
        const SizedBox(height: 8),
        const SectionTitle('发放代金券'),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '面值（元）', hintText: '100.00'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _scope,
                decoration: const InputDecoration(labelText: '适用范围'),
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('全场 all')),
                  DropdownMenuItem(value: 'course', child: Text('课程 course')),
                ],
                onChanged: (v) => setState(() => _scope = v ?? 'all'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _batch,
                decoration: const InputDecoration(
                  labelText: '批次号（幂等键，可留空自动生成）',
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _bonusType,
                decoration: const InputDecoration(
                  labelText: '奖励类型（可选）',
                  hintText: 'first_completion 等',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _sourceRef,
          decoration: const InputDecoration(
            labelText: '来源引用（可选，如任务交付单号）',
          ),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: _issuing ? null : _issue,
            icon: const Icon(Icons.confirmation_number_outlined, size: 18),
            label: Text(_issuing ? '发放中…' : '发放代金券'),
          ),
        ),
        const SizedBox(height: 24),
        if (_overview != null) ...[
          const SectionTitle('账户'),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: StudioColors.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: StudioColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('账户 ${_overview!.accountId}'),
                const SizedBox(height: 6),
                Text(
                  '可用余额 ${_money(_overview!.balanceCents)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: StudioColors.text,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionTitle('代金券（${_overview!.vouchers.length} 张）'),
          if (_overview!.vouchers.isEmpty)
            const EmptyView('暂无代金券')
          else
            _voucherTable(_overview!.vouchers),
          const SizedBox(height: 20),
          SectionTitle('消费流水（${_overview!.transactions.length} 条）'),
          if (_overview!.transactions.isEmpty)
            const EmptyView('暂无流水')
          else
            _transactionTable(_overview!.transactions),
        ],
      ],
    );
  }

  Widget _voucherTable(List<WalletVoucher> vouchers) {
    return Container(
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('券 id')),
            DataColumn(label: Text('面值')),
            DataColumn(label: Text('范围')),
            DataColumn(label: Text('状态')),
            DataColumn(label: Text('有效期')),
            DataColumn(label: Text('渠道')),
          ],
          rows: [
            for (final v in vouchers)
              DataRow(
                cells: [
                  DataCell(Text('${v.id}')),
                  DataCell(Text(_money(v.amountCents))),
                  DataCell(Text(v.scope)),
                  DataCell(StatusTag(label: v.status, tone: StatusTone.info)),
                  DataCell(Text(v.expiresAt.isEmpty ? '—' : v.expiresAt.split('T').first)),
                  DataCell(Text(v.channel ?? '—')),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _transactionTable(List<WalletTransaction> transactions) {
    return Container(
      decoration: BoxDecoration(
        color: StudioColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: StudioColors.divider),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: const [
            DataColumn(label: Text('类型')),
            DataColumn(label: Text('金额')),
            DataColumn(label: Text('订单')),
            DataColumn(label: Text('时间')),
          ],
          rows: [
            for (final tx in transactions)
              DataRow(
                cells: [
                  DataCell(Text(tx.type)),
                  DataCell(Text(_money(tx.amountCents))),
                  DataCell(Text(tx.orderId ?? '—')),
                  DataCell(Text(tx.createdAt.isEmpty ? '—' : tx.createdAt.split('T').first)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
