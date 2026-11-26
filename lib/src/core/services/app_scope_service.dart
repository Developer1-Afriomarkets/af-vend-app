import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:medusa_admin/src/core/di/di.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

enum AppScope {
  vendor,
  logistics,
  rider,
  intern,
  admin;

  String get label {
    switch (this) {
      case AppScope.vendor:
        return 'Vendor Operations';
      case AppScope.logistics:
        return 'Logistics Hub & Dispatch';
      case AppScope.rider:
        return 'Rider & Delivery Runs';
      case AppScope.intern:
        return 'Intern Workspace';
      case AppScope.admin:
        return 'Administrative Overview';
    }
  }

  String get shortLabel {
    switch (this) {
      case AppScope.vendor:
        return 'Vendor';
      case AppScope.logistics:
        return 'Logistics';
      case AppScope.rider:
        return 'Rider';
      case AppScope.intern:
        return 'Intern';
      case AppScope.admin:
        return 'Admin';
    }
  }

  String get badgeEmoji {
    switch (this) {
      case AppScope.vendor:
        return '🛍️';
      case AppScope.logistics:
        return '🚚';
      case AppScope.rider:
        return '🛵';
      case AppScope.intern:
        return '🎓';
      case AppScope.admin:
        return '🛡️';
    }
  }

  String get description {
    switch (this) {
      case AppScope.vendor:
        return 'Manage store products, sales orders, packaging readiness & pickup requests';
      case AppScope.logistics:
        return 'Handle regional collection stations, inbound packages & fleet dispatch';
      case AppScope.rider:
        return 'Execute assigned delivery runs, contact customers & submit proof of delivery';
      case AppScope.intern:
        return 'Complete operational tasks, pitch growth initiatives & earn Academy XP';
      case AppScope.admin:
        return 'Full platform oversight across all stores, logistics partners & stations';
    }
  }

  IconData get icon {
    switch (this) {
      case AppScope.vendor:
        return Icons.storefront_rounded;
      case AppScope.logistics:
        return Icons.local_shipping_rounded;
      case AppScope.rider:
        return Icons.two_wheeler_rounded;
      case AppScope.intern:
        return Icons.school_rounded;
      case AppScope.admin:
        return Icons.admin_panel_settings_rounded;
    }
  }

  Color get color {
    switch (this) {
      case AppScope.vendor:
        return const Color(0xFF344F16); // Forest Green
      case AppScope.logistics:
        return const Color(0xFF059669); // Emerald Green
      case AppScope.rider:
        return const Color(0xFF2563EB); // Vibrant Blue
      case AppScope.intern:
        return const Color(0xFF0F766E); // Deep Teal
      case AppScope.admin:
        return const Color(0xFF7C3AED); // Deep Purple
    }
  }

  Color get accentColor {
    switch (this) {
      case AppScope.vendor:
        return const Color(0xFFE48629); // Amber
      case AppScope.logistics:
        return const Color(0xFF10B981); // Bright Emerald
      case AppScope.rider:
        return const Color(0xFF3B82F6); // Sky Blue
      case AppScope.intern:
        return const Color(0xFF14B8A6); // Teal Accent
      case AppScope.admin:
        return const Color(0xFF8B5CF6); // Violet
    }
  }
}

class AppScopeService {
  static const String _prefKey = 'afrio_active_app_scope';
  static const String _prefAccountTypeKey = 'afrio_user_account_type';
  static const String _prefRoleKey = 'afrio_user_role';
  static const String _prefAllowedScopesKey = 'afrio_user_allowed_scopes';
  static const String _prefRiderOnlineKey = 'afrio_rider_is_online';

  static Map<String, dynamic>? _cachedMetadata;
  static String? _cachedRole;
  static String? _cachedUserId;
  static String? _cachedUserEmail;

  static Map<String, dynamic>? get cachedMetadata => _cachedMetadata;
  static String? get cachedRole => _cachedRole;
  static String? get currentUserId => _cachedUserId;
  static String? get currentUserEmail => _cachedUserEmail;

  static String get displayName {
    final meta = _cachedMetadata ?? {};
    final name = (meta['business_name'] ??
            meta['company_name'] ??
            meta['store_name'] ??
            meta['full_name'] ??
            meta['name'] ??
            '')
        .toString()
        .trim();
    return name;
  }

  static String get organizationName {
    final meta = _cachedMetadata ?? {};
    final name = (meta['company_name'] ??
            meta['business_name'] ??
            meta['logistics_org_name'] ??
            meta['org_name'] ??
            '')
        .toString()
        .trim();
    if (name.isNotEmpty) return name;
    return 'Afriomarkets Logistics Hub';
  }

  static String? get currentLogisticsOrgId {
    final meta = _cachedMetadata ?? {};
    final orgId = meta['logistics_org_id']?.toString().trim();
    if (orgId != null && orgId.isNotEmpty && orgId != 'null') return orgId;
    return null;
  }

  static String? get currentStoreId {
    final meta = _cachedMetadata ?? {};
    final storeId = meta['store_id']?.toString().trim();
    if (storeId != null && storeId.isNotEmpty && storeId != 'null') return storeId;
    return null;
  }

  static final ValueNotifier<AppScope> activeScopeNotifier =
      ValueNotifier<AppScope>(AppScope.vendor);

  static final ValueNotifier<List<AppScope>> allowedScopesNotifier =
      ValueNotifier<List<AppScope>>([AppScope.vendor]);

  static final ValueNotifier<bool> isRiderOnlineNotifier =
      ValueNotifier<bool>(false);

  static AppScope get currentScope => activeScopeNotifier.value;
  static AppScope get activeScope => activeScopeNotifier.value;
  static List<AppScope> get allowedScopes => allowedScopesNotifier.value;
  static bool get hasMultipleScopes => allowedScopes.length > 1;
  static bool get isRiderOnline => isRiderOnlineNotifier.value;

  static bool get isVendor => currentScope == AppScope.vendor;
  static bool get isLogistics => currentScope == AppScope.logistics;
  static bool get isRider => currentScope == AppScope.rider;
  static bool get isIntern => currentScope == AppScope.intern;
  static bool get isAdmin => currentScope == AppScope.admin;

  static bool get isLogisticsAdmin {
    final meta = _cachedMetadata ?? {};
    final accType = (meta['account_type'] ?? '').toString().toLowerCase();
    final logRole = (meta['logistics_role'] ?? '').toString().toLowerCase();
    final role = (_cachedRole ?? '').toLowerCase();
    return accType == 'logistics_org' || logRole == 'admin' || role.contains('admin');
  }

  static bool get isLogisticsStaff => (isLogistics || isRider) && !isLogisticsAdmin;

  static bool get isVendorAdmin {
    final meta = _cachedMetadata ?? {};
    final accType = (meta['account_type'] ?? '').toString().toLowerCase();
    final vendorRole = (meta['vendor_role'] ?? '').toString().toLowerCase();
    final role = (_cachedRole ?? '').toLowerCase();
    return accType == 'vendor' ||
        vendorRole == 'owner' ||
        vendorRole == 'admin' ||
        role.contains('admin') ||
        !accType.contains('staff');
  }

  static bool get isVendorStaff => isVendor && !isVendorAdmin;

  static String get logisticsRoleTitle =>
      isLogisticsAdmin ? 'Fleet Admin (Owner)' : 'Dispatch Staff';
  static String get vendorRoleTitle =>
      isVendorAdmin ? 'Store Owner' : 'Store Staff';

  /// Toggles rider online state and persists it to Supabase `staff.contact_info.is_online`,
  /// Medusa `user.metadata.is_online`, and SharedPreferences.
  static Future<bool> toggleRiderOnline([bool? value]) async {
    final nextVal = value ?? !isRiderOnlineNotifier.value;
    isRiderOnlineNotifier.value = nextVal;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefRiderOnlineKey, nextVal);
    } catch (_) {}

    _cachedMetadata ??= {};
    _cachedMetadata!['is_online'] = nextVal;

    bool persistedRemote = false;

    // 1. Persist to Supabase `staff.contact_info.is_online`
    try {
      final supabase = Supabase.instance.client;
      final orgId = currentLogisticsOrgId;
      final email = (_cachedUserEmail ?? _cachedMetadata?['email']?.toString() ?? '').trim().toLowerCase();
      final userId = _cachedUserId;

      List<dynamic> rows = [];
      if (orgId != null && orgId.isNotEmpty) {
        final parsedOrg = int.tryParse(orgId);
        if (parsedOrg != null) {
          rows = await supabase.from('staff').select('*').eq('org_id', parsedOrg);
        }
      }
      if (rows.isEmpty && email.isNotEmpty) {
        rows = await supabase.from('staff').select('*').limit(100);
      }

      Map<String, dynamic>? matchedStaff;
      for (final raw in rows) {
        if (raw is! Map) continue;
        final row = Map<String, dynamic>.from(raw);
        final contact = row['contact_info'] is Map
            ? Map<String, dynamic>.from(row['contact_info'] as Map)
            : <String, dynamic>{};
        final rowEmail = (contact['email'] ?? '').toString().trim().toLowerCase();
        final rowUserId = (contact['user_id'] ?? contact['medusa_user_id'] ?? '').toString();
        final rowName = (row['name'] ?? '').toString().trim().toLowerCase();
        if ((userId != null && rowUserId == userId) ||
            (email.isNotEmpty && rowEmail == email) ||
            (displayName.isNotEmpty && rowName == displayName.toLowerCase())) {
          matchedStaff = row;
          break;
        }
      }

      if (matchedStaff != null) {
        final contact = matchedStaff['contact_info'] is Map
            ? Map<String, dynamic>.from(matchedStaff['contact_info'] as Map)
            : <String, dynamic>{};
        contact['is_online'] = nextVal;
        contact['last_shift_change_at'] = DateTime.now().toIso8601String();
        if (userId != null) contact['user_id'] = userId;
        await supabase.from('staff').update({
          'contact_info': contact,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', matchedStaff['id']);
        persistedRemote = true;
      }
    } catch (e) {
      debugPrint('[AppScopeService] staff.contact_info.is_online update notice: $e');
    }

    // 2. Persist to Medusa `user.metadata.is_online`
    try {
      final userId = _cachedUserId;
      if (userId != null && userId.isNotEmpty) {
        final dio = getIt<Dio>();
        final updatedMeta = Map<String, dynamic>.from(_cachedMetadata ?? {});
        updatedMeta['is_online'] = nextVal;
        updatedMeta['last_shift_change_at'] = DateTime.now().toIso8601String();
        await dio.post('/admin/users/$userId', data: {
          'metadata': updatedMeta,
        });
        persistedRemote = true;
      }
    } catch (e) {
      debugPrint('[AppScopeService] user.metadata.is_online update notice: $e');
    }

    return persistedRemote;
  }

  /// Resets all cached user scope & preference state on logout.
  static Future<void> reset() async {
    _cachedMetadata = null;
    _cachedRole = null;
    _cachedUserId = null;
    _cachedUserEmail = null;
    activeScopeNotifier.value = AppScope.vendor;
    allowedScopesNotifier.value = [AppScope.vendor];
    isRiderOnlineNotifier.value = false;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
      await prefs.remove(_prefAccountTypeKey);
      await prefs.remove(_prefRoleKey);
      await prefs.remove(_prefAllowedScopesKey);
      await prefs.remove(_prefRiderOnlineKey);
    } catch (_) {}
  }

  static Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedAccountType = prefs.getString(_prefAccountTypeKey);
      final savedRole = prefs.getString(_prefRoleKey);
      final savedAllowedScopeNames = prefs.getStringList(_prefAllowedScopesKey);
      final savedOnline = prefs.getBool(_prefRiderOnlineKey);
      if (savedOnline != null) {
        isRiderOnlineNotifier.value = savedOnline;
      }

      if (savedAccountType != null ||
          savedRole != null ||
          savedAllowedScopeNames != null) {
        _cachedRole = savedRole;
        _cachedMetadata = {
          if (savedAccountType != null) 'account_type': savedAccountType,
          if (savedAllowedScopeNames != null)
            'allowed_scopes': savedAllowedScopeNames,
        };
        final computedScopes = _computeScopes(
          role: savedRole,
          metadata: _cachedMetadata,
        );
        allowedScopesNotifier.value = computedScopes;
      }

      final savedIndex = prefs.getInt(_prefKey);
      if (savedIndex != null &&
          savedIndex >= 0 &&
          savedIndex < AppScope.values.length) {
        final savedScope = AppScope.values[savedIndex];
        if (allowedScopes.contains(savedScope)) {
          activeScopeNotifier.value = savedScope;
        } else if (allowedScopes.isNotEmpty) {
          activeScopeNotifier.value = allowedScopes.first;
        }
      } else if (allowedScopes.isNotEmpty) {
        activeScopeNotifier.value = allowedScopes.first;
      }
    } catch (_) {}
  }

  static Future<void> addAllowedScope(AppScope newScope,
      {bool switchToNewScope = false}) async {
    final current = List<AppScope>.from(allowedScopesNotifier.value);
    if (!current.contains(newScope)) {
      current.add(newScope);
      allowedScopesNotifier.value = current;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final names = current.map((s) => s.name).toList();
      await prefs.setStringList(_prefAllowedScopesKey, names);

      _cachedMetadata ??= {};
      _cachedMetadata!['allowed_scopes'] = names;
    } catch (_) {}

    if (switchToNewScope) {
      await setScope(newScope);
    }
  }

  static Future<void> setUserMetadata(Map<String, dynamic>? metadata,
      [String? role]) async {
    if (metadata != null) {
      _cachedMetadata = Map<String, dynamic>.from(metadata);
      final metaUid = metadata['user_id']?.toString();
      if (metaUid != null && metaUid.isNotEmpty) _cachedUserId = metaUid;
      final metaEmail = metadata['email']?.toString();
      if (metaEmail != null && metaEmail.isNotEmpty) _cachedUserEmail = metaEmail;
      if (metadata['is_online'] is bool) {
        isRiderOnlineNotifier.value = metadata['is_online'] as bool;
      }
    }
    if (role != null) {
      _cachedRole = role;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      final accountType = metadata?['account_type']?.toString();
      if (accountType != null && accountType.isNotEmpty) {
        await prefs.setString(_prefAccountTypeKey, accountType);
      }
      if (role != null && role.isNotEmpty) {
        await prefs.setString(_prefRoleKey, role);
      }
    } catch (_) {}

    final scopes = _computeScopes(role: _cachedRole, metadata: _cachedMetadata);
    allowedScopesNotifier.value = scopes;

    if (!scopes.contains(activeScope)) {
      await setScope(scopes.first);
    }
  }

  static Future<void> setScope(AppScope scope) async {
    final targetScope = allowedScopes.contains(scope)
        ? scope
        : (allowedScopes.isNotEmpty ? allowedScopes.first : scope);

    activeScopeNotifier.value = targetScope;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_prefKey, targetScope.index);
    } catch (_) {}
  }

  static List<AppScope> _computeScopes(
      {String? role, Map<String, dynamic>? metadata, dynamic user}) {
    final roleStr = (role ?? '').toLowerCase();
    if (roleStr.contains('admin')) {
      return AppScope.values;
    }

    final meta = metadata ?? {};
    final accountType = (meta['account_type'] ?? '').toString().toLowerCase();
    final List<AppScope> scopes = [];

    if (meta['allowed_scopes'] is List) {
      for (final s in meta['allowed_scopes'] as List) {
        final str = s.toString().toLowerCase();
        if (str == 'vendor' && !scopes.contains(AppScope.vendor)) {
          scopes.add(AppScope.vendor);
        }
        if ((str == 'logistics' || str == 'logistics_org') &&
            !scopes.contains(AppScope.logistics)) {
          scopes.add(AppScope.logistics);
        }
        if ((str == 'rider' || str == 'logistics_staff') &&
            !scopes.contains(AppScope.rider)) {
          scopes.add(AppScope.rider);
        }
        if (str == 'intern' && !scopes.contains(AppScope.intern)) {
          scopes.add(AppScope.intern);
        }
        if (str == 'admin' && !scopes.contains(AppScope.admin)) {
          scopes.add(AppScope.admin);
        }
      }
    }

    if (accountType == 'logistics_org') {
      if (!scopes.contains(AppScope.logistics)) scopes.add(AppScope.logistics);
      if (!scopes.contains(AppScope.rider)) scopes.add(AppScope.rider);
    } else if (accountType == 'logistics_staff' || accountType == 'rider') {
      if (!scopes.contains(AppScope.rider)) scopes.add(AppScope.rider);
      if (!scopes.contains(AppScope.logistics)) scopes.add(AppScope.logistics);
    } else if (accountType == 'intern' || roleStr == 'intern') {
      if (!scopes.contains(AppScope.intern)) scopes.add(AppScope.intern);
    } else if (accountType == 'admin') {
      if (!scopes.contains(AppScope.admin)) scopes.add(AppScope.admin);
    } else if (accountType == 'vendor') {
      if (!scopes.contains(AppScope.vendor)) scopes.add(AppScope.vendor);
    }

    // Logistics Organization binding
    final logisticsOrgId = (meta['logistics_org_id'] ?? '').toString().trim();
    if (logisticsOrgId.isNotEmpty && logisticsOrgId != 'null') {
      if (!scopes.contains(AppScope.logistics)) scopes.add(AppScope.logistics);
      if (!scopes.contains(AppScope.rider)) scopes.add(AppScope.rider);
    }

    // Vendor Store binding
    String? userStoreId;
    try {
      userStoreId = user?.storeId?.toString() ??
          user?.store_id?.toString() ??
          meta['store_id']?.toString();
    } catch (_) {}
    if (userStoreId != null &&
        userStoreId.isNotEmpty &&
        userStoreId != 'null' &&
        !scopes.contains(AppScope.vendor)) {
      scopes.add(AppScope.vendor);
    }

    if (scopes.isEmpty) {
      scopes.add(AppScope.vendor);
    }

    return scopes;
  }

  static void updateAllowedScopesFromUser(dynamic user) {
    if (user == null) {
      if (_cachedMetadata != null || _cachedRole != null) {
        final scopes =
            _computeScopes(role: _cachedRole, metadata: _cachedMetadata);
        allowedScopesNotifier.value = scopes;
        if (!scopes.contains(activeScope)) setScope(scopes.first);
        return;
      }
      allowedScopesNotifier.value = [AppScope.vendor];
      return;
    }

    try {
      String? role;
      Map<String, dynamic>? meta;

      try {
        final uid = user.id?.toString();
        if (uid != null && uid.isNotEmpty) _cachedUserId = uid;
      } catch (_) {}

      try {
        final email = user.email?.toString();
        if (email != null && email.isNotEmpty) _cachedUserEmail = email;
      } catch (_) {}

      try {
        role = user.role?.toString();
      } catch (_) {}

      try {
        if (user.metadata is Map) {
          meta = Map<String, dynamic>.from(user.metadata as Map);
        }
      } catch (_) {}

      role ??= _cachedRole;
      meta ??= _cachedMetadata;

      if (meta != null && meta.isNotEmpty) {
        _cachedMetadata = meta;
        if (meta['is_online'] is bool) {
          isRiderOnlineNotifier.value = meta['is_online'] as bool;
        }
      }
      if (role != null && role.isNotEmpty) {
        _cachedRole = role;
      }

      final scopes = _computeScopes(role: role, metadata: meta, user: user);
      allowedScopesNotifier.value = scopes;

      final accountType = (meta?['account_type'] ?? '').toString().toLowerCase();
      if (accountType == 'logistics_org' && activeScope != AppScope.logistics) {
        setScope(AppScope.logistics);
      } else if (accountType == 'intern' && activeScope != AppScope.intern) {
        setScope(AppScope.intern);
      } else if (!scopes.contains(activeScope)) {
        setScope(scopes.first);
      }
    } catch (_) {
      if (_cachedMetadata != null) {
        final scopes =
            _computeScopes(role: _cachedRole, metadata: _cachedMetadata);
        allowedScopesNotifier.value = scopes;
        if (!scopes.contains(activeScope)) setScope(scopes.first);
      } else {
        allowedScopesNotifier.value = [AppScope.vendor];
      }
    }
  }
}
