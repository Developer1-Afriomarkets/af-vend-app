import 'package:auto_route/annotations.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:medusa_admin/src/core/di/di.dart';
import 'package:medusa_admin/src/core/extensions/snack_bar_extension.dart';
import 'package:medusa_admin/src/core/services/app_scope_service.dart';

const List<String> kNigerianStates = [
  'Abia',
  'Adamawa',
  'Akwa Ibom',
  'Anambra',
  'Bauchi',
  'Bayelsa',
  'Benue',
  'Borno',
  'Cross River',
  'Delta',
  'Ebonyi',
  'Edo',
  'Ekiti',
  'Enugu',
  'Federal Capital Territory',
  'Gombe',
  'Imo',
  'Jigawa',
  'Kaduna',
  'Kano',
  'Katsina',
  'Kebbi',
  'Kogi',
  'Kwara',
  'Lagos',
  'Nasarawa',
  'Niger',
  'Ogun',
  'Ondo',
  'Osun',
  'Oyo',
  'Plateau',
  'Rivers',
  'Sokoto',
  'Taraba',
  'Yobe',
  'Zamfara',
];

@RoutePage()
class ShippingView extends StatefulWidget {
  const ShippingView({super.key});

  @override
  State<ShippingView> createState() => _ShippingViewState();
}

class _ShippingViewState extends State<ShippingView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  bool _isSaving = false;

  // Shipping Options & Regions
  List<Map<String, dynamic>> _shippingOptions = [];
  List<Map<String, dynamic>> _regions = [];

  // Dynamic Shipping Rules
  Map<String, dynamic> _settings = {};
  List<Map<String, dynamic>> _stateRules = [];
  String _stateSearch = '';

  // Global Settings Controllers
  final _sameCityBaseCtrl = TextEditingController();
  final _sameCityPerKgCtrl = TextEditingController();
  final _interStateBaseCtrl = TextEditingController();
  final _interStatePerKgCtrl = TextEditingController();
  final _handlingFeeCtrl = TextEditingController();
  final _freeThresholdCtrl = TextEditingController();
  final _expressMultCtrl = TextEditingController();
  final _overnightMultCtrl = TextEditingController();

  // Simulator State
  String _simOriginState = 'Lagos';
  String _simDestCountry = 'NG';
  String _simDestState = 'Federal Capital Territory';
  final _simWeightCtrl = TextEditingController(text: '2.0');
  final _simSubtotalCtrl = TextEditingController(text: '25000');
  bool _isSimulating = false;
  Map<String, dynamic>? _simResult;

  bool get _canManageShipping =>
      AppScopeService.isAdmin || AppScopeService.isLogisticsAdmin;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _sameCityBaseCtrl.dispose();
    _sameCityPerKgCtrl.dispose();
    _interStateBaseCtrl.dispose();
    _interStatePerKgCtrl.dispose();
    _handlingFeeCtrl.dispose();
    _freeThresholdCtrl.dispose();
    _expressMultCtrl.dispose();
    _overnightMultCtrl.dispose();
    _simWeightCtrl.dispose();
    _simSubtotalCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final dio = getIt<Dio>();
      final orgId = AppScopeService.isLogistics
          ? AppScopeService.currentLogisticsOrgId
          : null;

      final results = await Future.wait([
        dio.get('/admin/shipping-options').catchError((_) => Response(
            requestOptions: RequestOptions(path: '/admin/shipping-options'),
            data: {'shipping_options': []})),
        dio.get('/admin/regions').catchError((_) => Response(
            requestOptions: RequestOptions(path: '/admin/regions'),
            data: {'regions': []})),
        dio
            .get('/admin/shipping-rules',
                queryParameters: orgId != null ? {'logistics_org_id': orgId} : null)
            .catchError((_) => Response(
                requestOptions: RequestOptions(path: '/admin/shipping-rules'),
                data: {})),
      ]);

      final optsRaw = (results[0].data is Map)
          ? (results[0].data['shipping_options'] as List? ?? [])
          : [];
      final regsRaw = (results[1].data is Map)
          ? (results[1].data['regions'] as List? ?? [])
          : [];
      final rulesData = (results[2].data is Map)
          ? Map<String, dynamic>.from(results[2].data as Map)
          : <String, dynamic>{};

      final settings = rulesData['settings'] is Map
          ? Map<String, dynamic>.from(rulesData['settings'] as Map)
          : <String, dynamic>{};
      final statesRaw = (rulesData['state_rules'] as List?) ??
          (rulesData['rules'] as List?) ??
          [];

      _sameCityBaseCtrl.text =
          (settings['same_city_base_ngn'] ?? settings['default_same_city_base'] ?? 1500)
              .toString();
      _sameCityPerKgCtrl.text =
          (settings['same_city_per_kg_ngn'] ?? settings['default_same_city_per_kg'] ?? 150)
              .toString();
      _interStateBaseCtrl.text =
          (settings['inter_state_base_ngn'] ?? settings['default_inter_state_base'] ?? 3500)
              .toString();
      _interStatePerKgCtrl.text =
          (settings['inter_state_per_kg_ngn'] ?? settings['default_inter_state_per_kg'] ?? 500)
              .toString();
      _handlingFeeCtrl.text =
          (settings['handling_fee_ngn'] ?? 0).toString();
      _freeThresholdCtrl.text =
          (settings['free_shipping_threshold_ngn'] ?? 0).toString();

      final multipliers = settings['speed_multipliers'] is Map
          ? Map<String, dynamic>.from(settings['speed_multipliers'] as Map)
          : <String, dynamic>{};
      _expressMultCtrl.text = (multipliers['express'] ?? 1.4).toString();
      _overnightMultCtrl.text = (multipliers['overnight'] ?? 1.8).toString();

      if (mounted) {
        setState(() {
          _shippingOptions = optsRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _regions = regsRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _settings = settings;
          _stateRules = statesRaw
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        context.showSnackBar('Failed to load shipping configuration: $e');
      }
    }
  }

  Future<void> _saveGlobalSettings() async {
    if (!_canManageShipping) {
      context.showSnackBar('Only Super Admins or Logistics Admins can edit tariffs.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final dio = getIt<Dio>();
      final payload = {
        'same_city_base_ngn': num.tryParse(_sameCityBaseCtrl.text.trim()) ?? 1500,
        'same_city_per_kg_ngn': num.tryParse(_sameCityPerKgCtrl.text.trim()) ?? 150,
        'inter_state_base_ngn': num.tryParse(_interStateBaseCtrl.text.trim()) ?? 3500,
        'inter_state_per_kg_ngn': num.tryParse(_interStatePerKgCtrl.text.trim()) ?? 500,
        'handling_fee_ngn': num.tryParse(_handlingFeeCtrl.text.trim()) ?? 0,
        'free_shipping_threshold_ngn':
            num.tryParse(_freeThresholdCtrl.text.trim()) ?? 0,
        'speed_multipliers': {
          'standard': 1.0,
          'express': double.tryParse(_expressMultCtrl.text.trim()) ?? 1.4,
          'overnight': double.tryParse(_overnightMultCtrl.text.trim()) ?? 1.8,
        },
      };
      await dio.put('/admin/shipping-rules', data: payload);
      if (mounted) {
        context.showSnackBar('Dynamic shipping tariff settings saved!');
        await _loadAll();
      }
    } catch (e) {
      if (mounted) {
        context.showSnackBar('Failed to save tariffs: $e');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _editStateRule(Map<String, dynamic> rule) async {
    if (!_canManageShipping) return;
    final stateName = (rule['state_name'] ?? rule['state'] ?? '').toString();
    final sameBaseCtrl = TextEditingController(
        text: (rule['same_city_base_ngn'] ?? rule['same_city_base'] ?? 1500)
            .toString());
    final sameKgCtrl = TextEditingController(
        text: (rule['same_city_per_kg_ngn'] ?? rule['same_city_per_kg'] ?? 150)
            .toString());
    final interBaseCtrl = TextEditingController(
        text: (rule['inter_state_base_ngn'] ?? rule['inter_state_base'] ?? 3500)
            .toString());
    final interKgCtrl = TextEditingController(
        text: (rule['inter_state_per_kg_ngn'] ?? rule['inter_state_per_kg'] ?? 500)
            .toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Corridor: $stateName'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: sameBaseCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Same-City Base (₦)', border: OutlineInputBorder()),
              ),
              const Gap(10),
              TextField(
                controller: sameKgCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Same-City Per Kg (₦)',
                    border: OutlineInputBorder()),
              ),
              const Gap(10),
              TextField(
                controller: interBaseCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Inter-State Base (₦)',
                    border: OutlineInputBorder()),
              ),
              const Gap(10),
              TextField(
                controller: interKgCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                    labelText: 'Inter-State Per Kg (₦)',
                    border: OutlineInputBorder()),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF344F16),
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save State Rule'),
          ),
        ],
      ),
    );

    if (saved == true) {
      try {
        final dio = getIt<Dio>();
        final orgId = AppScopeService.isLogistics
            ? AppScopeService.currentLogisticsOrgId
            : null;
        await dio.put('/admin/shipping-rules/state', data: {
          'state_name': stateName,
          if (orgId != null) 'logistics_org_id': orgId,
          'same_city_base_ngn': num.tryParse(sameBaseCtrl.text.trim()) ?? 1500,
          'same_city_per_kg_ngn': num.tryParse(sameKgCtrl.text.trim()) ?? 150,
          'inter_state_base_ngn':
              num.tryParse(interBaseCtrl.text.trim()) ?? 3500,
          'inter_state_per_kg_ngn':
              num.tryParse(interKgCtrl.text.trim()) ?? 500,
        });
        if (mounted) {
          context.showSnackBar('$stateName shipping rates updated!');
          await _loadAll();
        }
      } catch (e) {
        if (mounted) context.showSnackBar('Failed updating $stateName: $e');
      }
    }

    sameBaseCtrl.dispose();
    sameKgCtrl.dispose();
    interBaseCtrl.dispose();
    interKgCtrl.dispose();
  }

  Future<void> _showCreateOptionDialog() async {
    if (!_canManageShipping) {
      context.showSnackBar('Admin or Logistics Admin permission required.');
      return;
    }
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController(text: '0');
    String selectedRegionId =
        _regions.isNotEmpty ? _regions.first['id'].toString() : '';
    String priceType = 'calculated';
    String speedTier = 'standard';
    bool isReturn = false;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Shipping Option'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Option Name',
                    hintText: 'e.g. Afriomarkets Express Courier',
                    border: OutlineInputBorder(),
                  ),
                ),
                const Gap(12),
                if (_regions.isNotEmpty)
                  DropdownButtonFormField<String>(
                    value: selectedRegionId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Region', border: OutlineInputBorder()),
                    items: _regions
                        .map((r) => DropdownMenuItem<String>(
                              value: r['id'].toString(),
                              child: Text(
                                  '${r['name']} (${(r['currency_code'] ?? '').toString().toUpperCase()})'),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedRegionId = v);
                    },
                  ),
                const Gap(12),
                DropdownButtonFormField<String>(
                  value: priceType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'Pricing Mode', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(
                        value: 'calculated',
                        child: Text('Dynamic Calculated (Live Rules)')),
                    DropdownMenuItem(
                        value: 'flat_rate', child: Text('Flat Rate')),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => priceType = v);
                  },
                ),
                const Gap(12),
                if (priceType == 'calculated')
                  DropdownButtonFormField<String>(
                    value: speedTier,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Speed Tier', border: OutlineInputBorder()),
                    items: const [
                      DropdownMenuItem(
                          value: 'standard', child: Text('Standard (1.0x)')),
                      DropdownMenuItem(
                          value: 'express', child: Text('Express (1.4x)')),
                      DropdownMenuItem(
                          value: 'overnight',
                          child: Text('Priority / Overnight (1.8x)')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => speedTier = v);
                    },
                  )
                else
                  TextField(
                    controller: amountCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Flat Amount (major units, e.g. 2500)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                const Gap(8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Return Option', style: TextStyle(fontSize: 13)),
                  value: isReturn,
                  onChanged: (v) => setDialogState(() => isReturn = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF344F16),
                  foregroundColor: Colors.white),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Create Option'),
            ),
          ],
        ),
      ),
    );

    if (created == true && nameCtrl.text.trim().isNotEmpty) {
      try {
        final dio = getIt<Dio>();
        final spRes = await dio.get('/admin/shipping-profiles').catchError((_) =>
            Response(
                requestOptions: RequestOptions(path: '/admin/shipping-profiles'),
                data: {'shipping_profiles': []}));
        final profiles = (spRes.data is Map)
            ? (spRes.data['shipping_profiles'] as List? ?? [])
            : [];
        final profileId =
            profiles.isNotEmpty ? profiles.first['id'].toString() : 'sp_default';

        final majorAmt = double.tryParse(amountCtrl.text.trim()) ?? 0;
        await dio.post('/admin/shipping-options', data: {
          'name': nameCtrl.text.trim(),
          'region_id': selectedRegionId,
          'provider_id': 'custom-fulfillment-manual',
          'profile_id': profileId,
          'price_type': priceType,
          if (priceType == 'flat_rate') 'amount': (majorAmt * 100).round(),
          'is_return': isReturn,
          'data': {'id': 'custom-fulfillment-manual', 'speed': speedTier},
          'metadata': {'speed_tier': speedTier},
        });
        if (mounted) {
          context.showSnackBar('Shipping option created!');
          await _loadAll();
        }
      } catch (e) {
        if (mounted) context.showSnackBar('Failed creating option: $e');
      }
    }

    nameCtrl.dispose();
    amountCtrl.dispose();
  }

  Future<void> _deleteShippingOption(String id, String name) async {
    if (!_canManageShipping) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Shipping Option'),
        content: Text('Remove "$name" from active checkout methods?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade700,
                foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      try {
        await getIt<Dio>().delete('/admin/shipping-options/$id');
        if (mounted) {
          context.showSnackBar('Shipping option removed.');
          await _loadAll();
        }
      } catch (e) {
        if (mounted) context.showSnackBar('Delete failed: $e');
      }
    }
  }

  Future<void> _runSimulation() async {
    setState(() => _isSimulating = true);
    try {
      final dio = getIt<Dio>();
      final weightKg = double.tryParse(_simWeightCtrl.text.trim()) ?? 1.5;
      final subtotalNgn = double.tryParse(_simSubtotalCtrl.text.trim()) ?? 0;
      final currencyCode = _simDestCountry == 'NG'
          ? 'ngn'
          : (_simDestCountry == 'GH'
              ? 'ghs'
              : (_simDestCountry == 'GB' ? 'gbp' : 'usd'));

      final res = await dio.post('/store/shipping/estimate', data: {
        'origin_state': _simOriginState,
        'origin_country': 'NG',
        'destination_state': _simDestCountry == 'NG' ? _simDestState : '',
        'destination_country': _simDestCountry,
        'weight_kg': weightKg,
        'currency_code': currencyCode,
        'cart_subtotal': (subtotalNgn * 100).round(),
      });

      if (mounted) {
        setState(() {
          _simResult = res.data is Map
              ? Map<String, dynamic>.from(res.data as Map)
              : null;
          _isSimulating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSimulating = false);
        context.showSnackBar('Quote simulation failed: $e');
      }
    }
  }

  String _currSymbol(String? code) {
    switch ((code ?? 'ngn').toLowerCase()) {
      case 'ngn':
        return '₦';
      case 'ghs':
        return 'GH₵';
      case 'usd':
        return r'$';
      case 'gbp':
        return '£';
      case 'eur':
        return '€';
      default:
        return '${(code ?? 'NGN').toUpperCase()} ';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Dynamic Shipping & Tariffs',
          style: GoogleFonts.comfortaa(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _loadAll),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFE48629),
          labelColor: const Color(0xFFE48629),
          tabs: const [
            Tab(icon: Icon(Icons.local_shipping_outlined, size: 18), text: 'Options'),
            Tab(icon: Icon(Icons.grid_view_rounded, size: 18), text: 'Rate Matrix'),
            Tab(icon: Icon(Icons.calculate_outlined, size: 18), text: 'Quote Sim'),
          ],
        ),
      ),
      floatingActionButton: _canManageShipping && _tabController.index == 0
          ? FloatingActionButton.extended(
              onPressed: _showCreateOptionDialog,
              backgroundColor: const Color(0xFF344F16),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('New Option'),
            )
          : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOptionsTab(isDark),
                _buildRateMatrixTab(isDark),
                _buildSimulatorTab(isDark),
              ],
            ),
    );
  }

  Widget _buildOptionsTab(bool isDark) {
    final regionMap = {
      for (final r in _regions) r['id'].toString(): r,
    };

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF344F16), Color(0xFF1F310C)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.auto_awesome, color: Color(0xFFE48629)),
                const Gap(12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_shippingOptions.length} Active Checkout Options',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                      const Gap(2),
                      Text(
                        'Powered by custom-fulfillment-manual live Postgres tariff engine',
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                if (_canManageShipping)
                  IconButton(
                    onPressed: _showCreateOptionDialog,
                    icon: const Icon(Icons.add_circle, color: Color(0xFFE48629)),
                  ),
              ],
            ),
          ),
          const Gap(14),
          if (_shippingOptions.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No shipping options configured yet.',
                    style: TextStyle(color: Colors.grey)),
              ),
            )
          else
            ..._shippingOptions.map((opt) {
              final region = regionMap[opt['region_id']?.toString()];
              final currency =
                  (region?['currency_code'] ?? opt['region']?['currency_code'] ?? 'ngn')
                      .toString();
              final isCalc = opt['price_type'] == 'calculated';
              final isRet = opt['is_return'] == true;
              final rawAmt = opt['amount'];
              final amtDisplay = isCalc
                  ? 'Dynamic (Calculated)'
                  : '${_currSymbol(currency)}${((rawAmt is num ? rawAmt : 0) / 100).toStringAsFixed(2)}';
              final speed =
                  (opt['data'] is Map ? opt['data']['speed'] : null) ??
                      (opt['metadata'] is Map ? opt['metadata']['speed_tier'] : null) ??
                      'standard';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isDark ? Colors.white12 : Colors.black12,
                  ),
                ),
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: (isRet
                            ? Colors.orange
                            : isCalc
                                ? const Color(0xFF059669)
                                : Colors.blueGrey)
                        .withValues(alpha: 0.14),
                    child: Icon(
                      isRet
                          ? Icons.assignment_return_outlined
                          : isCalc
                              ? Icons.bolt_rounded
                              : Icons.local_shipping_outlined,
                      color: isRet
                          ? Colors.orange
                          : isCalc
                              ? const Color(0xFF059669)
                              : Colors.blueGrey,
                    ),
                  ),
                  title: Text(
                    (opt['name'] ?? 'Shipping Option').toString(),
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Gap(4),
                      Text(
                        '${region?['name'] ?? opt['region_id']} • ${currency.toUpperCase()} • Tier: ${speed.toString().toUpperCase()}',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      const Gap(2),
                      Text(
                        amtDisplay,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isCalc
                              ? const Color(0xFF059669)
                              : const Color(0xFFE48629),
                        ),
                      ),
                    ],
                  ),
                  trailing: _canManageShipping
                      ? IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.redAccent, size: 20),
                          onPressed: () => _deleteShippingOption(
                            opt['id'].toString(),
                            (opt['name'] ?? '').toString(),
                          ),
                        )
                      : null,
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildRateMatrixTab(bool isDark) {
    final filteredStates = _stateRules.where((r) {
      final name = (r['state_name'] ?? r['state'] ?? '').toString().toLowerCase();
      return _stateSearch.isEmpty || name.contains(_stateSearch.toLowerCase());
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune_rounded, color: Color(0xFF344F16)),
                      const Gap(8),
                      Text(
                        'Global Tariff Defaults (NGN)',
                        style: GoogleFonts.comfortaa(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                    ],
                  ),
                  const Gap(12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _sameCityBaseCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Same-City Base (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: TextField(
                          controller: _sameCityPerKgCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Same-City /kg (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _interStateBaseCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Inter-State Base (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: TextField(
                          controller: _interStatePerKgCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Inter-State /kg (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _handlingFeeCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Handling Fee (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: TextField(
                          controller: _freeThresholdCtrl,
                          enabled: _canManageShipping,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Free Shipping ≥ (₦)',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Gap(10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _expressMultCtrl,
                          enabled: _canManageShipping,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Express Multiplier',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const Gap(10),
                      Expanded(
                        child: TextField(
                          controller: _overnightMultCtrl,
                          enabled: _canManageShipping,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Overnight Multiplier',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_canManageShipping) ...[
                    const Gap(14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveGlobalSettings,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF344F16),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        icon: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white))
                            : const Icon(Icons.save_outlined, size: 18),
                        label: Text(_isSaving
                            ? 'Saving Tariffs...'
                            : 'Save Global Shipping Tariffs'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const Gap(16),
          Text(
            '37-State Nigerian Corridor Matrix (${filteredStates.length})',
            style: GoogleFonts.comfortaa(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const Gap(8),
          TextField(
            decoration: InputDecoration(
              hintText: 'Search state (e.g. Lagos, Enugu, Kano)...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onChanged: (v) => setState(() => _stateSearch = v),
          ),
          const Gap(10),
          ...filteredStates.map((rule) {
            final stateName =
                (rule['state_name'] ?? rule['state'] ?? 'Unknown').toString();
            final scBase =
                rule['same_city_base_ngn'] ?? rule['same_city_base'] ?? 0;
            final scKg =
                rule['same_city_per_kg_ngn'] ?? rule['same_city_per_kg'] ?? 0;
            final isBase =
                rule['inter_state_base_ngn'] ?? rule['inter_state_base'] ?? 0;
            final isKg =
                rule['inter_state_per_kg_ngn'] ?? rule['inter_state_per_kg'] ?? 0;

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              child: ListTile(
                dense: true,
                title: Text(stateName,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                  'Same-City: ₦$scBase + ₦$scKg/kg  •  Inter-State: ₦$isBase + ₦$isKg/kg',
                  style: const TextStyle(fontSize: 11.5),
                ),
                trailing: _canManageShipping
                    ? IconButton(
                        icon: const Icon(Icons.edit_outlined,
                            color: Color(0xFFE48629), size: 18),
                        onPressed: () => _editStateRule(rule),
                      )
                    : null,
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSimulatorTab(bool isDark) {
    final quotes = (_simResult?['quotes'] is List)
        ? List<Map<String, dynamic>>.from(
            (_simResult!['quotes'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)))
        : <Map<String, dynamic>>[];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Live Corridor Rate Simulator',
                  style: GoogleFonts.comfortaa(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const Gap(4),
                const Text(
                  'Queries live /store/shipping/estimate using real Postgres state tariffs, weight bands & live FX.',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey),
                ),
                const Gap(14),
                DropdownButtonFormField<String>(
                  value: _simOriginState,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Vendor Origin State (Nigeria)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: kNigerianStates
                      .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _simOriginState = v);
                  },
                ),
                const Gap(12),
                DropdownButtonFormField<String>(
                  value: _simDestCountry,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Destination Country',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'NG', child: Text('Nigeria (NGN)')),
                    DropdownMenuItem(value: 'GH', child: Text('Ghana (GHS)')),
                    DropdownMenuItem(
                        value: 'GB', child: Text('United Kingdom (GBP)')),
                    DropdownMenuItem(
                        value: 'US', child: Text('United States (USD)')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _simDestCountry = v);
                  },
                ),
                if (_simDestCountry == 'NG') ...[
                  const Gap(12),
                  DropdownButtonFormField<String>(
                    value: _simDestState,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Destination State',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: kNigerianStates
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _simDestState = v);
                    },
                  ),
                ],
                const Gap(12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _simWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Parcel Weight (kg)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const Gap(10),
                    Expanded(
                      child: TextField(
                        controller: _simSubtotalCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Cart Subtotal (₦)',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _isSimulating ? null : _runSimulation,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFE48629),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                    icon: _isSimulating
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.calculate_rounded, size: 18),
                    label: Text(_isSimulating
                        ? 'Calculating Live Quote...'
                        : 'Calculate Live Shipping Quote'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_simResult != null) ...[
          const Gap(16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF059669).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: const Color(0xFF059669).withValues(alpha: 0.35)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Route Corridor: ${(_simResult!['scenario'] ?? _simResult!['zone'] ?? 'Calculated').toString().toUpperCase()}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Color(0xFF059669)),
                ),
                const Gap(4),
                Text(
                  'Total Billable Weight: ${_simResult!['weight_kg'] ?? _simWeightCtrl.text} kg • Currency: ${(_simResult!['currency_code'] ?? 'NGN').toString().toUpperCase()}',
                  style: const TextStyle(fontSize: 12),
                ),
                if (quotes.isNotEmpty) ...[
                  const Gap(12),
                  ...quotes.map((q) {
                    final curr =
                        (_simResult!['currency_code'] ?? 'ngn').toString();
                    final amtMinor = (q['amount'] is num) ? q['amount'] as num : 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (q['label'] ?? q['speed'] ?? 'Standard').toString(),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                              Text(
                                (q['eta'] ?? '').toString(),
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                          Text(
                            '${_currSymbol(curr)}${(amtMinor / 100).toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                              color: Color(0xFF344F16),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
