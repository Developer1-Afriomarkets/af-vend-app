import 'package:medusa_admin/src/core/services/app_scope_service.dart';
import 'dart:developer';
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:gap/gap.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:medusa_admin/src/core/di/di.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/utils/easy_loading.dart';

@RoutePage()
class VendorWalletView extends StatefulWidget {
  const VendorWalletView({super.key});

  @override
  State<VendorWalletView> createState() => _VendorWalletViewState();
}

class _VendorWalletViewState extends State<VendorWalletView> with SingleTickerProviderStateMixin {
  String _getCurrencySymbol(String? code) {
    if (code == null) return '₦';
    switch (code.toUpperCase()) {
      case 'NGN': return '₦';
      case 'USD': return r'$';
      case 'EUR': return '€';
      case 'GBP': return '£';
      case 'GHS': return 'GH₵';
      case 'CAD': return r'CA$';
      case 'AUD': return r'AU$';
      default: return '${code.toUpperCase()} ';
    }
  }

  late TabController _tabController;
  bool _isLoading = true;

  // Wallet Overview Data
  Map<String, dynamic>? _walletData;
  Map<String, dynamic>? _bankAccount;
  List<dynamic> _ledger = [];
  List<dynamic> _payouts = [];
  String _selectedCurrency = 'NGN';
  bool _filterByCurrency = true;
  bool _didInitCurrency = false;

  /// Normalizes wallet balances across accounts & total_balance into UPPERCASE currency keys.
  Map<String, double> _normalizedBalances() {
    final map = <String, double>{};
    final accountsList = (_walletData?['accounts'] as List<dynamic>?) ?? const [];
    for (final a in accountsList) {
      if (a is Map) {
        final code = (a['currency'] ?? '').toString().trim().toUpperCase();
        if (code.isEmpty) continue;
        final bal = double.tryParse(a['balance']?.toString() ?? '0') ?? 0.0;
        map[code] = (map[code] ?? 0.0) + bal;
      }
    }
    if (map.isEmpty) {
      final wallet = _walletData?['wallet'] as Map<String, dynamic>?;
      final totalBalanceMap = (wallet?['total_balance'] as Map<String, dynamic>?) ?? {};
      for (final entry in totalBalanceMap.entries) {
        final code = entry.key.toString().trim().toUpperCase();
        if (code.isEmpty) continue;
        final bal = double.tryParse(entry.value?.toString() ?? '0') ?? 0.0;
        map[code] = bal;
      }
    }
    return map;
  }

  /// Resolves a transaction's immutable currency without falling back to _selectedCurrency.
  String _resolveTxCurrency(dynamic item) {
    if (item is! Map) return '';
    final meta = item['metadata'] is Map
        ? Map<String, dynamic>.from(item['metadata'] as Map)
        : const <String, dynamic>{};
    final accountsList = (_walletData?['accounts'] as List<dynamic>?) ?? const [];
    String? accCurrency;
    final accId = item['wallet_account_id']?.toString();
    if (accId != null) {
      for (final a in accountsList) {
        if (a is Map && a['id']?.toString() == accId) {
          accCurrency = a['currency']?.toString();
          break;
        }
      }
    }
    final raw = item['currency'] ??
        item['currency_code'] ??
        meta['credited_currency'] ??
        meta['currency'] ??
        accCurrency ??
        '';
    return raw.toString().trim().toUpperCase();
  }

  String _formatAmount(double val) {
    return val.toStringAsFixed(2);
  }

  // Bank Setup Controls
  List<Map<String, dynamic>> _banks = [];
  bool _isLoadingBanks = false;
  String? _selectedBankCode;
  String? _selectedBankName;
  final _accountNumberCtrl = TextEditingController();
  final _resolvedAccountNameCtrl = TextEditingController();
  bool _isResolvingAccount = false;
  bool _isAccountResolved = false;

  // Payout Controls
  final _payoutAmountCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAllWalletData();
    _loadBankList();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _accountNumberCtrl.dispose();
    _resolvedAccountNameCtrl.dispose();
    _payoutAmountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAllWalletData() async {
    setState(() => _isLoading = true);
    try {
      final dio = getIt<Dio>();
      
      // Load Wallet Overview
      final walletRes = await dio.get('/admin/vendor/wallet');
      if (walletRes.statusCode == 200 && walletRes.data != null) {
        _walletData = walletRes.data as Map<String, dynamic>;
        _bankAccount = (_walletData?['bankAccount'] as Map<String, dynamic>?) ??
            (_walletData?['bank_account'] as Map<String, dynamic>?);
        _ledger = (_walletData?['transactions'] as List<dynamic>?) ??
            (_walletData?['ledger'] as List<dynamic>?) ??
            (_walletData?['wallet'] is Map
                ? (_walletData!['wallet']['transactions'] as List<dynamic>?) ?? []
                : []);
        if (!_didInitCurrency) {
          final balances = _normalizedBalances();
          if ((balances['NGN'] ?? 0) > 0) {
            _selectedCurrency = 'NGN';
          } else if (balances.isNotEmpty) {
            final sorted = balances.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            _selectedCurrency = sorted.first.key;
          }
          _didInitCurrency = true;
        }
      }

      // Load Payout History
      final payoutRes = await dio.get('/admin/vendor/payouts');
      if (payoutRes.statusCode == 200 && payoutRes.data != null) {
        _payouts = (payoutRes.data['payouts'] as List<dynamic>?) ?? [];
      }
    } catch (e) {
      log('Error fetching vendor wallet data: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadBankList() async {
    setState(() => _isLoadingBanks = true);
    try {
      final dio = getIt<Dio>();
      final res = await dio.get('/admin/vendor/banks?country=nigeria');
      if (res.statusCode == 200 && res.data != null) {
        final list = (res.data['banks'] as List<dynamic>?) ?? [];
        setState(() {
          _banks = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          if (_banks.isNotEmpty) {
            _selectedBankCode = _banks.first['code']?.toString();
            _selectedBankName = _banks.first['name']?.toString();
          }
        });
      }
    } catch (e) {
      log('Error loading bank list: $e');
    } finally {
      if (mounted) setState(() => _isLoadingBanks = false);
    }
  }

  Future<void> _resolveBankAccount() async {
    final accNum = _accountNumberCtrl.text.trim();
    if (accNum.length < 10 || _selectedBankCode == null) {
      context.showSnackBar('Please enter a valid 10-digit account number');
      return;
    }

    setState(() => _isResolvingAccount = true);
    try {
      final dio = getIt<Dio>();
      final res = await dio.post('/admin/vendor/bank-account/resolve', data: {
        'account_number': accNum,
        'bank_code': _selectedBankCode,
      });

      if (res.statusCode == 200 && res.data != null && res.data['success'] == true) {
        setState(() {
          _resolvedAccountNameCtrl.text = res.data['account_name'] ?? 'Account Verified';
          _isAccountResolved = true;
        });
        context.showSnackBar('Account resolved: ${_resolvedAccountNameCtrl.text}');
      } else {
        context.showSnackBar('Unable to resolve account name. Please verify details.');
      }
    } catch (e) {
      context.showSnackBar('Error resolving bank account: ${e.toString()}');
    } finally {
      if (mounted) setState(() => _isResolvingAccount = false);
    }
  }

  Future<({bool ok, String message})> _requestOtp(String purpose) async {
    loading();
    try {
      final dio = getIt<Dio>();
      final res = await dio.post('/admin/vendor/otp/send', data: {'purpose': purpose});
      dismissLoading();
      if (res.statusCode == 200 && res.data is Map && res.data['success'] != false) {
        final msg = res.data['message']?.toString() ??
            '6-digit verification code sent to your registered email & phone.';
        if (mounted) context.showSnackBar(msg);
        return (ok: true, message: msg);
      }
      final errMsg = (res.data is Map ? res.data['message']?.toString() : null) ??
          'Could not send verification code. Please tap Resend Code.';
      if (mounted) context.showSnackBar(errMsg);
      return (ok: false, message: errMsg);
    } catch (e) {
      dismissLoading();
      String errMsg = 'Failed to send OTP. Tap Resend Code to try again.';
      if (e is DioException && e.response?.data is Map) {
        errMsg = e.response?.data['message']?.toString() ?? errMsg;
      }
      if (mounted) context.showSnackBar(errMsg);
      return (ok: false, message: errMsg);
    }
  }

  Future<void> _showSaveBankDialog() async {
    if (!_isAccountResolved) {
      context.showSnackBar('Please resolve your account number first.');
      return;
    }
    var otpStatus = await _requestOtp('bank_account_update');

    final otpCtrl = TextEditingController();
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Verify & Save Bank Account'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bank: ${_selectedBankName ?? ''}'),
              Text('Account Number: ${_accountNumberCtrl.text.trim()}'),
              Text('Account Name: ${_resolvedAccountNameCtrl.text}'),
              const Gap(12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: (otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: (otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red).withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      otpStatus.ok ? Icons.mark_email_read_outlined : Icons.warning_amber_rounded,
                      size: 16,
                      color: otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red.shade700,
                    ),
                    const Gap(8),
                    Expanded(
                      child: Text(
                        otpStatus.message,
                        style: TextStyle(
                          fontSize: 11,
                          color: otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Gap(12),
              TextField(
                controller: otpCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Enter 6-Digit OTP',
                  hintText: 'Enter 6-digit code',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
              const Gap(6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () async {
                    final next = await _requestOtp('bank_account_update');
                    setDialogState(() => otpStatus = next);
                  },
                  icon: const Icon(Icons.refresh, size: 14),
                  label: const Text('Resend Code', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Save Account')),
          ],
        ),
      ),
    );

    if (confirmed == true && otpCtrl.text.trim().isNotEmpty) {
      loading();
      try {
        final dio = getIt<Dio>();
        final res = await dio.post('/admin/vendor/bank-account/save', data: {
          'bank_code': _selectedBankCode,
          'bank_name': _selectedBankName,
          'account_number': _accountNumberCtrl.text.trim(),
          'otp_code': otpCtrl.text.trim(),
        });
        dismissLoading();
        if (res.statusCode == 200 && res.data['success'] == true) {
          context.showSnackBar('Business bank account saved successfully!');
          _loadAllWalletData();
        } else {
          context.showSnackBar(res.data['message'] ?? 'Failed to save bank account');
        }
      } catch (e) {
        dismissLoading();
        context.showSnackBar('Error: ${e.toString()}');
      }
    }
  }

  Future<void> _showPayoutRequestDialog() async {
    if (_bankAccount == null || _bankAccount!['account_number'] == null) {
      context.showSnackBar('Please configure your payout bank account first.');
      return;
    }
    var otpStatus = await _requestOtp('payout_request');

    final balances = _normalizedBalances();
    final availableCurrencies = balances.keys.toList();
    if (availableCurrencies.isEmpty) availableCurrencies.addAll(['NGN', 'USD']);
    String selectedCurrency = availableCurrencies.contains(_selectedCurrency)
        ? _selectedCurrency
        : (availableCurrencies.contains('NGN') ? 'NGN' : availableCurrencies.first);

    final otpCtrl = TextEditingController();
    _payoutAmountCtrl.clear();
    if (!mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Request Payout Withdrawal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Payout Bank: ${_bankAccount?['bank_name'] ?? ''} (${_bankAccount?['account_number'] ?? ''})'),
                const Gap(12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: (otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red).withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        otpStatus.ok ? Icons.mark_email_read_outlined : Icons.warning_amber_rounded,
                        size: 16,
                        color: otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red.shade700,
                      ),
                      const Gap(8),
                      Expanded(
                        child: Text(
                          otpStatus.message,
                          style: TextStyle(
                            fontSize: 11,
                            color: otpStatus.ok ? const Color(0xFF1B3A0A) : Colors.red.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(12),
                if (availableCurrencies.length > 1) ...[
                  DropdownButtonFormField<String>(
                    value: selectedCurrency,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Select Payout Currency',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: availableCurrencies.map((c) {
                      final bal = _formatAmount(balances[c] ?? 0);
                      return DropdownMenuItem(
                        value: c,
                        child: Text('$c (${_getCurrencySymbol(c)}$bal available)'),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setDialogState(() => selectedCurrency = val);
                    },
                  ),
                  const Gap(12),
                ],
                TextField(
                  controller: _payoutAmountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Amount ($selectedCurrency)',
                    hintText: 'e.g. 50000',
                    prefixText: _getCurrencySymbol(selectedCurrency),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const Gap(12),
                TextField(
                  controller: otpCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Enter 6-Digit OTP',
                    hintText: 'Enter 6-digit code',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const Gap(6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () async {
                      final next = await _requestOtp('payout_request');
                      setDialogState(() => otpStatus = next);
                    },
                    icon: const Icon(Icons.refresh, size: 14),
                    label: const Text('Resend OTP', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.of(dialogCtx).pop(true), child: const Text('Submit Payout')),
          ],
        ),
      ),
    );

    if (confirmed == true && _payoutAmountCtrl.text.trim().isNotEmpty && otpCtrl.text.trim().isNotEmpty) {
      loading();
      try {
        final dio = getIt<Dio>();
        final res = await dio.post('/admin/vendor/payout/request', data: {
          'amount': double.tryParse(_payoutAmountCtrl.text.trim()) ?? 0,
          'currency': selectedCurrency.toLowerCase(),
          'otp_code': otpCtrl.text.trim(),
        });
        dismissLoading();
        if (res.statusCode == 200 && res.data['success'] == true) {
          context.showSnackBar('Payout request submitted successfully!');
          _loadAllWalletData();
        } else {
          context.showSnackBar(res.data['message'] ?? 'Payout request failed');
        }
      } catch (e) {
        dismissLoading();
        context.showSnackBar('Error: ${e.toString()}');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            final popped = await context.maybePop();
            if (!popped && context.mounted) {
              Navigator.of(context).maybePop();
            }
          },
        ),
        title: Text(
          AppScopeService.isLogistics
              ? 'Logistics Org Clearing Wallet'
              : AppScopeService.isRider
                  ? 'Rider Earnings & Payout Wallet'
                  : AppScopeService.isAdmin
                      ? 'Platform Treasury & Clearing'
                      : 'Vendor Merchant Wallet',
        ),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(54),
          child: Container(
            height: 44,
            margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 5.0),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(14.0),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(12.0),
                color: AppScopeService.activeScope.accentColor,
                boxShadow: [
                  BoxShadow(
                    color: AppScopeService.activeScope.accentColor.withValues(alpha: 0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.white,
              unselectedLabelColor: isDark ? Colors.white70 : Colors.black87,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13.0,
                letterSpacing: -0.2,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13.0,
              ),
              tabs: const [
                Tab(icon: Icon(LucideIcons.wallet, size: 16), text: 'Overview'),
                Tab(icon: Icon(LucideIcons.landmark, size: 16), text: 'Bank Account'),
                Tab(icon: Icon(LucideIcons.history, size: 16), text: 'Payouts'),
              ],
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAllWalletData,
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildOverviewTab(isDark),
                  _buildBankAccountTab(isDark),
                  _buildPayoutsTab(isDark),
                ],
              ),
            ),
    );
  }

  Widget _buildOverviewTab(bool isDark) {
    final balances = _normalizedBalances();
    final allCurrencies = balances.keys.isNotEmpty
        ? balances.keys.toList()
        : <String>['NGN'];
    final activeCurrency = allCurrencies.contains(_selectedCurrency)
        ? _selectedCurrency
        : (allCurrencies.contains('NGN') ? 'NGN' : allCurrencies.first);
    final activeBalance = balances[activeCurrency] ?? 0.0;

    // Pending escrow in activeCurrency
    double pendingInActive = 0.0;
    for (final tx in _ledger) {
      if (tx is Map && (tx['status']?.toString().toLowerCase() ?? '') == 'pending') {
        if (_resolveTxCurrency(tx) == activeCurrency) {
          final isCred = (tx['transaction_type'] ?? tx['type'] ?? 'credit').toString().toLowerCase() == 'credit';
          final amt = double.tryParse(tx['amount']?.toString() ?? '0') ?? 0.0;
          pendingInActive += isCred ? amt : -amt;
        }
      }
    }

    final visibleLedger = _filterByCurrency
        ? _ledger.where((tx) => _resolveTxCurrency(tx) == activeCurrency).toList()
        : _ledger;

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        // Balance Card
        Container(
          padding: const EdgeInsets.all(20.0),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: AppScopeService.isLogistics
                  ? (isDark ? [const Color(0xFF064E3B), const Color(0xFF022C22)] : [const Color(0xFF059669), const Color(0xFF10B981)])
                  : AppScopeService.isRider
                      ? (isDark ? [const Color(0xFF1E3A8A), const Color(0xFF172554)] : [const Color(0xFF2563EB), const Color(0xFF3B82F6)])
                      : AppScopeService.isAdmin
                          ? (isDark ? [const Color(0xFF4C1D95), const Color(0xFF2E1065)] : [const Color(0xFF7C3AED), const Color(0xFF8B5CF6)])
                          : (isDark ? [const Color(0xFF2C3E1B), const Color(0xFF1B2C10)] : [const Color(0xFF1B3A0A), const Color(0xFFE48629)]),
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20.0),
            boxShadow: [
              BoxShadow(
                color: AppScopeService.activeScope.accentColor.withValues(alpha: 0.2),
                blurRadius: 15,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppScopeService.isLogistics
                        ? 'Logistics Clearing Balance'
                        : AppScopeService.isRider
                            ? 'Available Courier Earnings'
                            : AppScopeService.isAdmin
                                ? 'Platform Master Treasury'
                                : 'Merchant Clearing Balance ($activeCurrency)',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
                    child: const Text('Active', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const Gap(8),
              Text(
                '${_getCurrencySymbol(activeCurrency)}${_formatAmount(activeBalance)} $activeCurrency',
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold),
              ),
              if (pendingInActive > 0) ...[
                const Gap(4),
                Text(
                  '${_getCurrencySymbol(activeCurrency)}${_formatAmount(pendingInActive)} pending in escrow',
                  style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                ),
              ],
              if (allCurrencies.isNotEmpty) ...[
                const Gap(12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ...allCurrencies.map((c) {
                      final amt = balances[c] ?? 0.0;
                      final isSelected = _filterByCurrency && c == activeCurrency;
                      return InkWell(
                        onTap: () => setState(() {
                          _selectedCurrency = c;
                          _filterByCurrency = true;
                        }),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.white : Colors.white.withOpacity(0.18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isSelected ? Colors.white : Colors.white24),
                          ),
                          child: Text(
                            '${_getCurrencySymbol(c)}${_formatAmount(amt)} $c',
                            style: TextStyle(
                              color: isSelected ? const Color(0xFF1B3A0A) : Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }),
                    InkWell(
                      onTap: () => setState(() => _filterByCurrency = false),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: !_filterByCurrency ? Colors.white : Colors.white.withOpacity(0.18),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: !_filterByCurrency ? Colors.white : Colors.white24),
                        ),
                        child: Text(
                          'All (${_ledger.length})',
                          style: TextStyle(
                            color: !_filterByCurrency ? const Color(0xFF1B3A0A) : Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const Gap(16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _showPayoutRequestDialog,
                      icon: const Icon(LucideIcons.arrowUpRight, size: 16),
                      label: const Text('Request Payout'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.blue.shade900,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Gap(20),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _filterByCurrency
                  ? '$activeCurrency Ledger (${visibleLedger.length})'
                  : 'All Wallets Ledger (${visibleLedger.length})',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            if (_filterByCurrency && _ledger.length > visibleLedger.length)
              TextButton(
                onPressed: () => setState(() => _filterByCurrency = false),
                child: Text('View All (${_ledger.length})', style: const TextStyle(fontSize: 12)),
              ),
          ],
        ),
        const Gap(8),
        if (visibleLedger.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24.0),
            child: Center(
              child: Text(
                _filterByCurrency
                    ? 'No $activeCurrency transactions recorded yet.'
                    : 'No recent wallet transactions found.',
                style: const TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ...visibleLedger.map((item) {
            final type = (item['transaction_type'] ?? item['type'] ?? 'credit').toString();
            final amount = item['amount'] ?? 0;
            final meta = item['metadata'] is Map ? Map<String, dynamic>.from(item['metadata'] as Map) : const <String, dynamic>{};
            final currencyCode = _resolveTxCurrency(item);
            final isCredit = type.toLowerCase() == 'credit' || type.toLowerCase() == 'deposit';
            final orderId = meta['order_id']?.toString();
            final origCur = meta['order_currency']?.toString();
            final origSub = meta['items_subtotal_major'];
            final hasFxNote = origCur != null && origSub != null && currencyCode.isNotEmpty && origCur.toUpperCase() != currencyCode;
            final statusStr = (item['status'] ?? '').toString().toUpperCase();
            final subtitleParts = <String>[
              item['created_at']?.toString().split('T').first ?? '',
              if (currencyCode.isNotEmpty) currencyCode,
              if (statusStr.isNotEmpty) statusStr,
              if (hasFxNote) 'from ${_getCurrencySymbol(origCur)}$origSub',
            ].where((s) => s.isNotEmpty).join(' • ');
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isCredit ? Colors.green.shade50 : Colors.red.shade50,
                  child: Icon(
                    isCredit ? LucideIcons.arrowDownLeft : LucideIcons.arrowUpRight,
                    color: isCredit ? Colors.green : Colors.red,
                    size: 20,
                  ),
                ),
                title: Text(
                  item['description'] ?? (orderId != null ? 'Order Credit ($orderId)' : 'Transaction'),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(subtitleParts),
                trailing: Text(
                  '${isCredit ? "+" : "-"}${currencyCode.isNotEmpty ? _getCurrencySymbol(currencyCode) : ""}$amount',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isCredit ? Colors.green.shade700 : Colors.red.shade700,
                    fontSize: 15,
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildBankAccountTab(bool isDark) {
    final hasBank = _bankAccount != null && _bankAccount!['account_number'] != null;

    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        if (hasBank) ...[
          Card(
            elevation: 1,
            color: Theme.of(context).colorScheme.primary.withOpacity(0.06),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.checkCircle2, color: Colors.green, size: 20),
                      const Gap(8),
                      Expanded(
                        child: Text(
                          AppScopeService.isLogistics
                              ? 'Configured Corporate Settlement Account'
                              : AppScopeService.isRider
                                  ? 'Configured Courier Payout Account'
                                  : 'Configured Business Settlement Account',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Text('Bank Name: ${_bankAccount?['bank_name'] ?? ''}', style: const TextStyle(fontSize: 14)),
                  const Gap(4),
                  Text('Account Number: ${_bankAccount?['account_number'] ?? ''}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const Gap(4),
                  Text(
                    'Account Name: ${_bankAccount?['account_name'] ?? (AppScopeService.isLogistics ? 'Verified Logistics Partner' : AppScopeService.isRider ? 'Verified Courier' : 'Verified Merchant')}',
                    style: const TextStyle(fontSize: 14),
                  ),
                ],
              ),
            ),
          ),
          const Gap(20),
          const Text('Update Payout Bank Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const Gap(8),
        ] else ...[
          Text(
            AppScopeService.isLogistics
                ? 'Setup Corporate Settlement Account'
                : AppScopeService.isRider
                    ? 'Setup Courier Payout Account'
                    : 'Setup Merchant Settlement Account',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const Gap(4),
          Text(
            AppScopeService.isLogistics
                ? 'Configure your corporate business bank account (CAC/RC registered) to receive automated freight deposits and dispatch fee settlements.'
                : AppScopeService.isRider
                    ? 'Configure your personal bank account for automated deposits of completed delivery drop fees and customer tips.'
                    : 'Configure your verified business bank account to receive automatic sales payouts.',
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const Gap(16),
        ],

        // Searchable Bank Autocomplete Field
        if (_isLoadingBanks)
          const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
        else
          Autocomplete<Map<String, dynamic>>(
            initialValue: TextEditingValue(text: _selectedBankName ?? ''),
            displayStringForOption: (option) => option['name']?.toString() ?? '',
            optionsBuilder: (TextEditingValue textEditingValue) {
              if (textEditingValue.text.isEmpty) {
                return _banks.take(15);
              }
              final query = textEditingValue.text.toLowerCase();
              return _banks.where((Map<String, dynamic> b) {
                final name = (b['name']?.toString() ?? '').toLowerCase();
                return name.contains(query);
              });
            },
            onSelected: (Map<String, dynamic> selection) {
              setState(() {
                _selectedBankCode = selection['code']?.toString();
                _selectedBankName = selection['name']?.toString();
                _isAccountResolved = false;
              });
            },
            fieldViewBuilder: (context, fieldTextEditingController, fieldFocusNode, onFieldSubmitted) {
              return TextFormField(
                controller: fieldTextEditingController,
                focusNode: fieldFocusNode,
                decoration: InputDecoration(
                  labelText: 'Select or Search Bank (e.g. Zenith, Kuda, GTB)',
                  hintText: 'Type bank name to filter...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  prefixIcon: const Icon(LucideIcons.landmark, size: 20),
                  suffixIcon: fieldTextEditingController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            fieldTextEditingController.clear();
                            setState(() {
                              _selectedBankCode = null;
                              _selectedBankName = null;
                              _isAccountResolved = false;
                            });
                          },
                        )
                      : const Icon(Icons.arrow_drop_down),
                ),
                validator: (val) {
                  if (_selectedBankCode == null || _selectedBankCode!.isEmpty) {
                    return 'Please search and select a bank';
                  }
                  return null;
                },
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 6.0,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: MediaQuery.of(context).size.width - 64,
                    constraints: const BoxConstraints(maxHeight: 250),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.3)),
                    ),
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      shrinkWrap: true,
                      itemCount: options.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (BuildContext context, int index) {
                        final option = options.elementAt(index);
                        return ListTile(
                          dense: true,
                          leading: const Icon(LucideIcons.building, size: 16, color: Color(0xFFE48629)),
                          title: Text(
                            option['name']?.toString() ?? '',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                          onTap: () {
                            onSelected(option);
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        const Gap(14),

        // Account Number Input
        TextField(
          controller: _accountNumberCtrl,
          keyboardType: TextInputType.number,
          maxLength: 10,
          decoration: InputDecoration(
            labelText: 'Account Number',
            hintText: '0123456789',
            prefixIcon: const Icon(LucideIcons.hash, size: 20),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onChanged: (_) {
            if (_isAccountResolved) setState(() => _isAccountResolved = false);
          },
        ),
        const Gap(10),

        ElevatedButton.icon(
          onPressed: _isResolvingAccount ? null : _resolveBankAccount,
          icon: _isResolvingAccount ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(LucideIcons.search, size: 18),
          label: Text(_isResolvingAccount ? 'Resolving Account...' : 'Resolve Account Name'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),

        if (_isAccountResolved) ...[
          const Gap(14),
          TextField(
            controller: _resolvedAccountNameCtrl,
            readOnly: true,
            decoration: InputDecoration(
              labelText: 'Verified Account Name',
              prefixIcon: const Icon(LucideIcons.userCheck, color: Colors.green, size: 20),
              filled: true,
              fillColor: Colors.green.withOpacity(0.08),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const Gap(16),
          ElevatedButton.icon(
            onPressed: _showSaveBankDialog,
            icon: const Icon(LucideIcons.save, size: 18),
            label: const Text('Verify via OTP & Save Bank Account'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPayoutsTab(bool isDark) {
    return ListView(
      padding: const EdgeInsets.all(16.0),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(child: Text('Payout Requests & Settlements', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
            const Gap(8),
            OutlinedButton.icon(
              onPressed: _showPayoutRequestDialog,
              icon: const Icon(LucideIcons.plus, size: 16),
              label: const Text('New Payout'),
            ),
          ],
        ),
        const Gap(12),
        if (_payouts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36.0),
            child: Center(child: Text('No payout history found.', style: TextStyle(color: Colors.grey))),
          )
        else
          ..._payouts.map((payout) {
            final status = payout['status'] ?? 'pending';
            final amount = payout['amount'] ?? 0;
            final isSuccess = status == 'completed' || status == 'success';

            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: isSuccess ? Colors.green.shade50 : Colors.amber.shade50,
                  child: Icon(
                    isSuccess ? LucideIcons.check : LucideIcons.clock,
                    color: isSuccess ? Colors.green : Colors.amber.shade800,
                    size: 20,
                  ),
                ),
                title: Text('${_getCurrencySymbol(payout["currency"]?.toString())}$amount ${(payout["currency"] ?? "NGN").toString().toUpperCase()} Withdrawal', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text('Requested: ${payout['created_at']?.toString().split('T').first ?? ''}'),
                trailing: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSuccess ? Colors.green.withOpacity(0.15) : Colors.amber.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    status.toString().toUpperCase(),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isSuccess ? Colors.green.shade800 : Colors.amber.shade900,
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }
}