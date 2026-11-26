import 'dart:math';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:medusa_admin/src/core/di/di.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/services/app_scope_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class HaggleDeskView extends StatefulWidget {
  const HaggleDeskView({super.key});

  @override
  State<HaggleDeskView> createState() => _HaggleDeskViewState();
}

class _HaggleDeskViewState extends State<HaggleDeskView> {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _sessions = [];
  bool _isLoading = true;
  String _statusFilter = 'all';
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _loadSessions();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    if (_channel != null) {
      _supabase.removeChannel(_channel!);
    }
    super.dispose();
  }

  void _subscribeRealtime() {
    _channel = _supabase
        .channel('vendor_haggle_desk_sessions')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'haggle_session',
          callback: (_) => _loadSessions(silent: true),
        )
        .subscribe();
  }

  Future<void> _loadSessions({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final storeId = AppScopeService.currentStoreId;
      final isAdmin = AppScopeService.isAdmin;

      dynamic query = _supabase.from('haggle_session').select('*');
      if (!isAdmin && storeId != null && storeId.isNotEmpty) {
        query = query.eq('store_id', storeId);
      }
      final rows = await query.order('updated_at', ascending: false).limit(100);
      if (mounted) {
        setState(() {
          _sessions = List<Map<String, dynamic>>.from(rows);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        if (!silent) context.showSnackBar('Error loading haggle sessions: $e');
      }
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'accepted':
        return const Color(0xFF059669);
      case 'countered':
        return const Color(0xFFE48629);
      case 'rejected':
      case 'expired':
        return Colors.redAccent;
      default:
        return const Color(0xFF2563EB);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _sessions.where((s) {
      if (_statusFilter == 'all') return true;
      return (s['status'] ?? 'open').toString().toLowerCase() == _statusFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Live Haggle Desk',
          style: GoogleFonts.comfortaa(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadSessions),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: ['all', 'open', 'countered', 'accepted', 'rejected']
                  .map((st) {
                final selected = _statusFilter == st;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(st.toUpperCase(),
                        style: const TextStyle(fontSize: 11)),
                    selected: selected,
                    selectedColor: const Color(0xFF344F16),
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : null,
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _statusFilter = st),
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.forum_outlined,
                                  size: 48, color: Colors.grey.shade400),
                              const Gap(10),
                              Text(
                                'No active haggle negotiations yet.',
                                style: GoogleFonts.comfortaa(
                                    fontWeight: FontWeight.bold),
                              ),
                              const Gap(4),
                              const Text(
                                'When customers make an offer on your storefront or app, live threads appear here.',
                                textAlign: TextAlign.center,
                                style:
                                    TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadSessions,
                        child: ListView.separated(
                          padding: const EdgeInsets.all(14),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Gap(10),
                          itemBuilder: (context, index) {
                            final s = filtered[index];
                            final status = (s['status'] ?? 'open').toString();
                            final offer = s['current_offer'] ?? s['initial_offer'] ?? 0;
                            final currency =
                                (s['currency_code'] ?? 'NGN').toString().toUpperCase();
                            final buyer = (s['customer_name'] ??
                                    s['customer_email'] ??
                                    'Marketplace Buyer')
                                .toString();
                            final prodTitle =
                                (s['product_title'] ?? s['product_id'] ?? 'Product')
                                    .toString();

                            return Card(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.all(12),
                                leading: CircleAvatar(
                                  backgroundColor:
                                      _statusColor(status).withValues(alpha: 0.14),
                                  child: Icon(Icons.handshake_outlined,
                                      color: _statusColor(status)),
                                ),
                                title: Text(
                                  prodTitle,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Gap(3),
                                    Text('Buyer: $buyer',
                                        style: const TextStyle(fontSize: 12)),
                                    const Gap(2),
                                    Text(
                                      'Current Offer: $currency ${NumberFormat('#,##0.##').format(num.tryParse(offer.toString()) ?? 0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF344F16),
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    if (s['deal_code'] != null &&
                                        s['deal_code'].toString().isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Deal Code: ${s['deal_code']}',
                                          style: const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFFE48629),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                trailing: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _statusColor(status)
                                        .withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    status.toUpperCase(),
                                    style: TextStyle(
                                      color: _statusColor(status),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          _HaggleThreadView(session: s),
                                    ),
                                  );
                                  _loadSessions(silent: true);
                                },
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _HaggleThreadView extends StatefulWidget {
  const _HaggleThreadView({required this.session});
  final Map<String, dynamic> session;

  @override
  State<_HaggleThreadView> createState() => _HaggleThreadViewState();
}

class _HaggleThreadViewState extends State<_HaggleThreadView> {
  final _supabase = Supabase.instance.client;
  late Map<String, dynamic> _session;
  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  final _msgCtrl = TextEditingController();
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _session = Map<String, dynamic>.from(widget.session);
    _loadMessages();
    _subscribeMessages();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    if (_channel != null) _supabase.removeChannel(_channel!);
    super.dispose();
  }

  void _subscribeMessages() {
    final sid = _session['id'].toString();
    _channel = _supabase
        .channel('vendor_haggle_msgs_$sid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'haggle_messages',
          callback: (payload) {
            if (payload.newRecord['session_id']?.toString() == sid) {
              _loadMessages(silent: true);
            }
          },
        )
        .subscribe();
  }

  Future<void> _loadMessages({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final rows = await _supabase
          .from('haggle_messages')
          .select('*')
          .eq('session_id', _session['id'])
          .order('created_at', ascending: true);
      final freshSession = await _supabase
          .from('haggle_session')
          .select('*')
          .eq('id', _session['id'])
          .maybeSingle();
      if (mounted) {
        setState(() {
          _messages = List<Map<String, dynamic>>.from(rows);
          if (freshSession != null) _session = Map<String, dynamic>.from(freshSession);
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendMessage(String text, {num? offerAmount, String msgType = 'text'}) async {
    if (text.trim().isEmpty && offerAmount == null) return;
    setState(() => _isSending = true);
    try {
      await _supabase.from('haggle_messages').insert({
        'session_id': _session['id'],
        'sender_role': 'vendor',
        'sender_id': AppScopeService.currentUserId ?? 'vendor',
        'message': text.trim(),
        'message_type': msgType,
        if (offerAmount != null) 'offer_amount': offerAmount,
      });
      _msgCtrl.clear();
      await _loadMessages(silent: true);
    } catch (e) {
      if (mounted) context.showSnackBar('Failed to send: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendCounterOffer() async {
    final ctrl = TextEditingController(
        text: (_session['current_offer'] ?? '').toString());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send Counter-Offer'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                'Counter Price (${(_session['currency_code'] ?? 'NGN').toString().toUpperCase()})',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE48629),
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Send Counter'),
          ),
        ],
      ),
    );
    final amt = num.tryParse(ctrl.text.trim());
    ctrl.dispose();
    if (confirmed == true && amt != null && amt > 0) {
      setState(() => _isSending = true);
      try {
        await _supabase.from('haggle_session').update({
          'current_offer': amt,
          'status': 'countered',
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', _session['id']);
        await _sendMessage(
          'Counter-offer proposed: ${(_session['currency_code'] ?? 'NGN').toString().toUpperCase()} ${NumberFormat('#,##0.##').format(amt)}',
          offerAmount: amt,
          msgType: 'counter_offer',
        );
      } catch (e) {
        if (mounted) context.showSnackBar('Counter-offer failed: $e');
      } finally {
        if (mounted) setState(() => _isSending = false);
      }
    }
  }

  Future<void> _acceptOfferAndGenerateCode() async {
    final offer = num.tryParse((_session['current_offer'] ?? _session['initial_offer'] ?? 0).toString()) ?? 0;
    final originalPrice = num.tryParse((_session['original_price'] ?? 0).toString()) ?? 0;
    final discountMajor = (originalPrice > offer && offer > 0) ? (originalPrice - offer) : 0;

    setState(() => _isSending = true);
    try {
      final rnd = Random().nextInt(8999) + 1000;
      final dealCode = 'HAGGLE-$rnd';

      // Create a real single-use Medusa V1 discount if we know the discount delta
      try {
        final dio = getIt<Dio>();
        final regRes = await dio.get('/admin/regions');
        final regions = (regRes.data is Map && regRes.data['regions'] is List)
            ? (regRes.data['regions'] as List)
                .map((r) => r['id'].toString())
                .toList()
            : <String>[];

        if (discountMajor > 0 && regions.isNotEmpty) {
          final prodId = _session['product_id']?.toString();
          await dio.post('/admin/discounts', data: {
            'code': dealCode,
            'is_dynamic': false,
            'usage_limit': 1,
            'regions': regions,
            'rule': {
              'type': 'fixed',
              'value': (discountMajor * 100).round(),
              'allocation': prodId != null && prodId.isNotEmpty ? 'item' : 'total',
              'description': 'Haggle Deal for ${_session['product_title'] ?? 'Product'}',
              if (prodId != null && prodId.isNotEmpty)
                'conditions': [
                  {
                    'operator': 'in',
                    'products': [prodId],
                  }
                ],
            },
          });
        }
      } catch (e) {
        debugPrint('[HaggleDesk] Medusa discount creation notice: $e');
      }

      await _supabase.from('haggle_session').update({
        'status': 'accepted',
        'deal_code': dealCode,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', _session['id']);

      await _sendMessage(
        'Deal Accepted! Use promo code $dealCode at checkout to lock in ${(_session['currency_code'] ?? 'NGN').toString().toUpperCase()} ${NumberFormat('#,##0.##').format(offer)}.',
        offerAmount: offer,
        msgType: 'deal_code',
      );
      if (mounted) {
        context.showSnackBar('Offer accepted & Deal Code $dealCode issued!');
      }
    } catch (e) {
      if (mounted) context.showSnackBar('Accept failed: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _rejectOffer() async {
    setState(() => _isSending = true);
    try {
      await _supabase.from('haggle_session').update({
        'status': 'rejected',
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', _session['id']);
      await _sendMessage('Offer declined by vendor.', msgType: 'system');
    } catch (e) {
      if (mounted) context.showSnackBar('Reject failed: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = (_session['status'] ?? 'open').toString();
    final dealCode = _session['deal_code']?.toString();
    final currency =
        (_session['currency_code'] ?? 'NGN').toString().toUpperCase();
    final offer = _session['current_offer'] ?? _session['initial_offer'] ?? 0;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              (_session['product_title'] ?? 'Haggle Thread').toString(),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              'Offer: $currency ${NumberFormat('#,##0.##').format(num.tryParse(offer.toString()) ?? 0)} • ${status.toUpperCase()}',
              style: const TextStyle(fontSize: 11, color: Color(0xFFE48629)),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          if (dealCode != null && dealCode.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: const Color(0xFF059669).withValues(alpha: 0.12),
              child: Row(
                children: [
                  const Icon(Icons.confirmation_number_outlined,
                      color: Color(0xFF059669), size: 18),
                  const Gap(8),
                  Expanded(
                    child: Text(
                      'Issued Deal Code: $dealCode',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF059669)),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: dealCode));
                      context.showSnackBar('Deal code copied!');
                    },
                  ),
                ],
              ),
            )
          else if (status != 'rejected')
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSending ? null : _acceptOfferAndGenerateCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Accept & Issue Code',
                          style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                  const Gap(8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isSending ? null : _sendCounterOffer,
                      icon: const Icon(Icons.swap_horiz, size: 16),
                      label: const Text('Counter', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                  const Gap(8),
                  IconButton(
                    onPressed: _isSending ? null : _rejectOffer,
                    icon: const Icon(Icons.close, color: Colors.redAccent),
                    tooltip: 'Decline Offer',
                  ),
                ],
              ),
            ),
          const Divider(height: 1),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: _messages.length,
                    itemBuilder: (context, idx) {
                      final m = _messages[idx];
                      final isVendor =
                          (m['sender_role'] ?? '').toString() == 'vendor';
                      return Align(
                        alignment: isVendor
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          constraints: BoxConstraints(
                              maxWidth:
                                  MediaQuery.of(context).size.width * 0.78),
                          decoration: BoxDecoration(
                            color: isVendor
                                ? const Color(0xFF344F16)
                                : Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(14),
                            border: isVendor
                                ? null
                                : Border.all(color: Colors.black12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (m['message'] ?? '').toString(),
                                style: TextStyle(
                                  color: isVendor ? Colors.white : null,
                                  fontSize: 13,
                                ),
                              ),
                              if (m['offer_amount'] != null) ...[
                                const Gap(4),
                                Text(
                                  'Offer: $currency ${NumberFormat('#,##0.##').format(num.tryParse(m['offer_amount'].toString()) ?? 0)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isVendor
                                        ? const Color(0xFFF8B55B)
                                        : const Color(0xFFE48629),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgCtrl,
                      decoration: InputDecoration(
                        hintText: 'Write a message to buyer...',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                    ),
                  ),
                  const Gap(8),
                  CircleAvatar(
                    backgroundColor: const Color(0xFF344F16),
                    child: IconButton(
                      icon: const Icon(Icons.send_rounded,
                          color: Colors.white, size: 18),
                      onPressed: _isSending
                          ? null
                          : () => _sendMessage(_msgCtrl.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
