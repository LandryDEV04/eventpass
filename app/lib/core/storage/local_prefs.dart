import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineScanEntry extends Equatable {
  const OfflineScanEntry({
    required this.clientOpId,
    required this.eventId,
    required this.payload,
    required this.scannedAt,
  });

  factory OfflineScanEntry.fromJson(Map<String, dynamic> json) => OfflineScanEntry(
        clientOpId: json['clientOpId'] as String,
        eventId: json['eventId'] as String,
        payload: json['payload'] as String,
        scannedAt: DateTime.parse(json['scannedAt'] as String),
      );

  final String clientOpId;
  final String eventId;
  final String payload;
  final DateTime scannedAt;

  Map<String, dynamic> toJson() => {
        'clientOpId': clientOpId,
        'eventId': eventId,
        'payload': payload,
        'scannedAt': scannedAt.toUtc().toIso8601String(),
      };

  @override
  List<Object?> get props => [clientOpId, eventId, payload, scannedAt];
}

abstract interface class LocalPrefs {
  Future<Set<String>> getFavoriteEventIds();
  Future<Set<String>> toggleFavoriteEvent(String eventId);

  Future<List<OfflineScanEntry>> getOfflineScans(String eventId);
  Future<List<OfflineScanEntry>> getAllOfflineScans();
  Future<void> addOfflineScan(OfflineScanEntry entry);
  Future<void> removeOfflineScans(List<String> clientOpIds);

  Future<bool> getOfflineMode();
  Future<void> setOfflineMode(bool enabled);
}

class SharedPrefsLocalStore implements LocalPrefs {
  static const _favKey = 'favorite_event_ids';
  static const _outboxKey = 'offline_scan_outbox';
  static const _offlineModeKey = 'scanner_offline_mode';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  @override
  Future<Set<String>> getFavoriteEventIds() async {
    final prefs = await _prefs;
    return (prefs.getStringList(_favKey) ?? const []).toSet();
  }

  @override
  Future<Set<String>> toggleFavoriteEvent(String eventId) async {
    final prefs = await _prefs;
    final current = (prefs.getStringList(_favKey) ?? const []).toSet();
    if (!current.add(eventId)) {
      current.remove(eventId);
    }
    await prefs.setStringList(_favKey, current.toList());
    return current;
  }

  @override
  Future<List<OfflineScanEntry>> getAllOfflineScans() async {
    final prefs = await _prefs;
    final raw = prefs.getString(_outboxKey);
    if (raw == null || raw.isEmpty) return const [];
    final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    return list.map(OfflineScanEntry.fromJson).toList();
  }

  @override
  Future<List<OfflineScanEntry>> getOfflineScans(String eventId) async {
    final all = await getAllOfflineScans();
    return all.where((e) => e.eventId == eventId).toList();
  }

  @override
  Future<void> addOfflineScan(OfflineScanEntry entry) async {
    final prefs = await _prefs;
    final all = [...await getAllOfflineScans(), entry];
    await prefs.setString(
      _outboxKey,
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<void> removeOfflineScans(List<String> clientOpIds) async {
    if (clientOpIds.isEmpty) return;
    final prefs = await _prefs;
    final toRemove = clientOpIds.toSet();
    final remaining = (await getAllOfflineScans())
        .where((e) => !toRemove.contains(e.clientOpId))
        .toList();
    await prefs.setString(
      _outboxKey,
      jsonEncode(remaining.map((e) => e.toJson()).toList()),
    );
  }

  @override
  Future<bool> getOfflineMode() async {
    final prefs = await _prefs;
    return prefs.getBool(_offlineModeKey) ?? false;
  }

  @override
  Future<void> setOfflineMode(bool enabled) async {
    final prefs = await _prefs;
    await prefs.setBool(_offlineModeKey, enabled);
  }
}
