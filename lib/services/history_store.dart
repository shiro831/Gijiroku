import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';

import '../models/meeting.dart';

/// 会議履歴（Hive / Web では IndexedDB）
class HistoryStore {
  static const _boxName = 'gisoku_meetings';
  Box<String>? _box;

  Future<void> init() async {
    await Hive.initFlutter();
    _box = await Hive.openBox<String>(_boxName);
  }

  List<Meeting> all() {
    final box = _box;
    if (box == null) return [];
    final list = <Meeting>[];
    for (final v in box.values) {
      try {
        list.add(Meeting.fromJson(jsonDecode(v) as Map<String, dynamic>));
      } catch (_) {}
    }
    list.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return list;
  }

  Future<void> save(Meeting m) async {
    if (m.isEmpty) return;
    await _box?.put(m.id, jsonEncode(m.toJson()));
  }

  Future<void> delete(String id) async => _box?.delete(id);

  Future<void> clear() async => _box?.clear();
}
