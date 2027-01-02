import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_service.dart';
import 'game_settings_service.dart';

/// Local in-app inbox scoped to the active player.
///
/// Legacy unscoped notifications are retained and imported into the guest
/// namespace only. They are never copied into a newly signed-in account.
class InAppNotificationService {
  static const _legacyStorageKey = 'lughz_in_app_notifications_v1';
  static const _storagePrefix = 'lughz_in_app_notifications_v2';
  static const _legacyMigrationKey =
      'lughz_in_app_notifications_guest_migrated_v2';
  static const maxItems = 50;
  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);

  static String _activeScope([String? scope]) {
    final value = (scope ?? CloudService.currentUser?.id ?? 'guest_device').trim();
    return value.isEmpty ? 'guest_device' : value;
  }

  static String _storageKey(String scope) =>
      '${_storagePrefix}_${Uri.encodeComponent(scope)}';

  static Future<String> _keyForScope(
    SharedPreferences prefs, {
    String? scope,
  }) async {
    final activeScope = _activeScope(scope);
    final key = _storageKey(activeScope);
    if (activeScope == 'guest_device' &&
        prefs.getBool(_legacyMigrationKey) != true) {
      final legacy = prefs.getString(_legacyStorageKey);
      if (legacy != null && !prefs.containsKey(key)) {
        // There is no reliable owner on the old unscoped key. Preserve it for
        // guest play only rather than expose a previous account's messages.
        await prefs.setString(key, legacy);
      }
      await prefs.setBool(_legacyMigrationKey, true);
    }
    return key;
  }

  static Future<List<Map<String, dynamic>>> _read(
    SharedPreferences prefs,
    String key,
  ) async {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    try {
      return (jsonDecode(raw) as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
        ..sort((a, b) => (b['createdAt'] ?? '').toString().compareTo(
              (a['createdAt'] ?? '').toString(),
            ));
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  static Future<List<Map<String, dynamic>>> all({String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _keyForScope(prefs, scope: scope);
    return _read(prefs, key);
  }

  static Future<int> unreadCount({String? scope}) async {
    final items = await all(scope: scope);
    final count = items.where((item) => item['read'] != true).length;
    unreadCountNotifier.value = count;
    return count;
  }

  static Future<void> add({
    required String id,
    required String title,
    required String body,
    String icon = '✨',
    String action = 'journey',
    String actionLabel = 'افتح الرحلة',
    String? scope,
  }) async {
    if (id.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final key = await _keyForScope(prefs, scope: scope);
    final items = await _read(prefs, key);
    if (items.any((item) => item['id'] == id)) return;
    items.insert(0, {
      'id': id,
      'title': title,
      'body': body,
      'icon': icon,
      'action': action,
      'actionLabel': actionLabel,
      'read': false,
      'createdAt': DateTime.now().toUtc().toIso8601String(),
    });
    if (items.length > maxItems) {
      items.removeRange(maxItems, items.length);
    }
    await prefs.setString(key, jsonEncode(items));
    unreadCountNotifier.value = items.where((item) => item['read'] != true).length;
    await GameSettingsService.notificationFeedback();
  }

  static Future<void> markRead(String id, {String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _keyForScope(prefs, scope: scope);
    final items = await _read(prefs, key);
    for (final item in items) {
      if (item['id'] == id) item['read'] = true;
    }
    await prefs.setString(key, jsonEncode(items));
    unreadCountNotifier.value = items.where((item) => item['read'] != true).length;
  }

  static Future<void> markAllRead({String? scope}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = await _keyForScope(prefs, scope: scope);
    final items = await _read(prefs, key);
    for (final item in items) {
      item['read'] = true;
    }
    await prefs.setString(key, jsonEncode(items));
    unreadCountNotifier.value = 0;
  }
}
