import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

/// Stockage local des tâches (clé `pyramid.tasks.v1`), partagé avec les futures apps.
class TaskStore extends ChangeNotifier {
  TaskStore._();
  static final TaskStore instance = TaskStore._();

  static const _key = 'pyramid.tasks.v1';
  final List<TaskItem> _items = [];
  bool _loaded = false;

  List<TaskItem> get items => List.unmodifiable(_items);

  Future<void> load() async {
    if (_loaded) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final list = jsonDecode(raw) as List;
        _items
          ..clear()
          ..addAll(list.map((e) => TaskItem.fromJson(Map<String, dynamic>.from(e as Map))));
      }
    } catch (_) {}
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(_items.map((t) => t.toJson()).toList()));
  }

  Future<void> add(TaskItem task) async {
    await load();
    _items.insert(0, task);
    notifyListeners();
    await _save();
  }

  Future<void> toggle(TaskItem task) async {
    task.done = !task.done;
    notifyListeners();
    await _save();
  }

  Future<void> remove(TaskItem task) async {
    _items.removeWhere((t) => t.id == task.id);
    notifyListeners();
    await _save();
  }
}
