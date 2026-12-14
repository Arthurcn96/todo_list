import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_list/models/task.dart';
import 'package:todo_list/models/task_group.dart';

/// Guarda as pastas ("Tarefas", "Livros", "Projetos"...), a pasta selecionada
/// e a preferência de esconder o texto das tarefas.
class TaskController extends ChangeNotifier {
  TaskController({
    List<TaskGroup>? groups,
    int selectedIndex = 0,
    bool hidden = false,
    bool hideCompleted = false,
    this.storageKey = _defaultStorageKey,
    List<TaskGroup>? defaultGroups,
  })  : _groups = _ensureGroups(groups, defaultGroups),
        _hidden = hidden,
        _hideCompleted = hideCompleted {
    _selectedIndex = selectedIndex.clamp(0, _groups.length - 1);
    _nextTaskId = _maxTaskId(_groups) + 1;
    _nextGroupId = _maxGroupId(_groups) + 1;
  }

  static const _defaultStorageKey = 'todo_list_state_v1';
  static const trabalhoStorageKey = 'todo_list_trabalho_state_v1';

  final String storageKey;
  final List<TaskGroup> _groups;
  late int _selectedIndex;
  late int _nextTaskId;
  late int _nextGroupId;
  bool _hidden;
  bool _hideCompleted;

  static List<TaskGroup> _ensureGroups(
    List<TaskGroup>? groups,
    List<TaskGroup>? defaultGroups,
  ) {
    if (groups != null && groups.isNotEmpty) {
      return List.of(groups);
    }
    if (defaultGroups != null && defaultGroups.isNotEmpty) {
      return List.of(defaultGroups);
    }
    return defaultPessoalGroups();
  }

  static List<TaskGroup> defaultPessoalGroups() {
    return [
      TaskGroup(
        id: 1,
        name: 'Tarefas',
        tasks: const [
          Task(id: 1, title: 'Revisar o design do app', done: true),
          Task(id: 2, title: 'Responder os e-mails', done: true),
          Task(id: 3, title: 'Comprar mantimentos'),
          Task(id: 4, title: 'Caminhar 20 minutos'),
          Task(id: 5, title: 'Ler 10 páginas'),
        ],
      ),
    ];
  }

  static List<TaskGroup> defaultTrabalhoGroups() {
    return [
      TaskGroup(
        id: 1,
        name: 'Tarefas',
        tasks: const [
          Task(id: 1, title: 'Planejamento semanal', done: true),
          Task(id: 2, title: 'Reunião de alinhamento'),
          Task(id: 3, title: 'Apresentar métricas'),
          Task(id: 4, title: 'Revisar relatórios'),
        ],
      ),
    ];
  }

  static int _maxTaskId(List<TaskGroup> groups) {
    var max = 0;
    for (final group in groups) {
      for (final task in group.tasks) {
        if (task.id > max) max = task.id;
      }
    }
    return max;
  }

  static int _maxGroupId(List<TaskGroup> groups) {
    var max = 0;
    for (final group in groups) {
      if (group.id > max) max = group.id;
    }
    return max;
  }

  List<TaskGroup> get groups => List.unmodifiable(_groups);

  TaskGroup get selected => _groups[_selectedIndex];

  int get selectedIndex => _selectedIndex;

  bool get hidden => _hidden;

  bool get hideCompleted => _hideCompleted;

  /// Tarefas que devem aparecer na lista (respeita "esconder concluídos").
  List<Task> visibleTasksOf(TaskGroup group) {
    if (!_hideCompleted) return group.tasks;
    return group.tasks.where((task) => !task.done).toList(growable: false);
  }

  int get pendingCount {
    var pending = 0;
    for (final group in _groups) {
      pending += group.tasks.where((task) => !task.done).length;
    }
    return pending;
  }

  int totalOf(TaskGroup group) => group.tasks.length;

  int doneOf(TaskGroup group) => group.tasks.where((task) => task.done).length;

  double progressOf(TaskGroup group) {
    if (group.tasks.isEmpty) return 0;
    return doneOf(group) / group.tasks.length;
  }

  void select(int index) {
    if (index < 0 || index >= _groups.length) return;
    if (index == _selectedIndex) return;

    _selectedIndex = index;
    notifyListeners();
    _save();
  }

  /// Move a pasta de [oldIndex] para [newIndex], mantendo a pasta selecionada
  /// selecionada (ajustando o índice dela).
  void reorderGroup(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= _groups.length) return;
    if (newIndex < 0 || newIndex >= _groups.length) return;
    if (oldIndex == newIndex) return;

    final selectedGroup = _groups[_selectedIndex];
    final group = _groups.removeAt(oldIndex);
    _groups.insert(newIndex, group);
    _selectedIndex = _groups.indexOf(selectedGroup);
    notifyListeners();
    _save();
  }

  TaskGroup addGroup(String name) {
    final trimmed = name.trim();
    final group = TaskGroup(
      id: _nextGroupId++,
      name: trimmed.isEmpty ? 'Nova pasta' : trimmed,
    );

    _groups.add(group);
    _selectedIndex = _groups.length - 1;
    notifyListeners();
    _save();

    return group;
  }

  void renameGroup(TaskGroup group, String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;

    final target = _findGroup(group.id);
    if (target == null || target.name == trimmed) return;

    target.name = trimmed;
    notifyListeners();
    _save();
  }

  void addTask(TaskGroup group, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final target = _findGroup(group.id);
    if (target == null) return;

    target.tasks.insert(0, Task(id: _nextTaskId++, title: trimmed));
    notifyListeners();
    _save();
  }

  void updateTask(TaskGroup group, Task task, String title) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final target = _findGroup(group.id);
    if (target == null) return;

    final index = target.tasks.indexWhere((item) => item.id == task.id);
    if (index == -1) return;

    target.tasks[index] = target.tasks[index].copyWith(title: trimmed);
    notifyListeners();
    _save();
  }

  void deleteTask(TaskGroup group, Task task) {
    final target = _findGroup(group.id);
    if (target == null) return;

    target.tasks.removeWhere((item) => item.id == task.id);
    notifyListeners();
    _save();
  }

  void toggle(TaskGroup group, Task task) {
    final target = _findGroup(group.id);
    if (target == null) return;

    final index = target.tasks.indexWhere((item) => item.id == task.id);
    if (index == -1) return;

    target.tasks[index] = target.tasks[index].copyWith(
      done: !target.tasks[index].done,
    );
    notifyListeners();
    _save();
  }

  /// Move as tarefas concluídas para o final da lista, mantendo a ordem relativa
  /// estável entre as pendentes e entre as concluídas.
  void sortCompletedToEnd([TaskGroup? group]) {
    var changed = false;

    void processGroup(TaskGroup target) {
      final uncompleted = <Task>[];
      final completed = <Task>[];

      for (final task in target.tasks) {
        if (task.done) {
          completed.add(task);
        } else {
          uncompleted.add(task);
        }
      }

      final reordered = [...uncompleted, ...completed];
      for (var i = 0; i < target.tasks.length; i++) {
        if (target.tasks[i].id != reordered[i].id) {
          changed = true;
          break;
        }
      }

      if (changed) {
        target.tasks.clear();
        target.tasks.addAll(reordered);
      }
    }

    if (group != null) {
      final target = _findGroup(group.id);
      if (target != null) processGroup(target);
    } else {
      for (final g in _groups) {
        processGroup(g);
      }
    }

    if (changed) {
      notifyListeners();
      _save();
    }
  }

  void reorderTasks(TaskGroup group, int oldIndex, int newIndex) {
    final target = _findGroup(group.id);
    if (target == null) return;

    // Com os concluídos escondidos, os índices vêm da lista visível. Move
    // apenas entre as tarefas visíveis e devolve cada uma ao seu lugar,
    // preservando as concluídas onde estavam.
    final visible = _hideCompleted
        ? target.tasks.where((task) => !task.done).toList()
        : List<Task>.of(target.tasks);

    if (oldIndex < 0 || oldIndex >= visible.length) return;
    if (newIndex < 0 || newIndex > visible.length) return;

    var adjustedNewIndex = newIndex;
    if (oldIndex < newIndex) {
      adjustedNewIndex -= 1;
    }
    if (oldIndex == adjustedNewIndex) return;

    final task = visible.removeAt(oldIndex);
    visible.insert(adjustedNewIndex, task);

    if (!_hideCompleted) {
      target.tasks
        ..clear()
        ..addAll(visible);
    } else {
      var next = 0;
      for (var i = 0; i < target.tasks.length; i++) {
        if (!target.tasks[i].done) {
          target.tasks[i] = visible[next++];
        }
      }
    }

    notifyListeners();
    _save();
  }

  void toggleHidden() {
    _hidden = !_hidden;
    notifyListeners();
    _save();
  }

  void toggleHideCompleted() {
    _hideCompleted = !_hideCompleted;
    notifyListeners();
    _save();
  }

  TaskGroup? _findGroup(int id) {
    for (final group in _groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
        'selectedIndex': _selectedIndex,
        'hidden': _hidden,
        'hideCompleted': _hideCompleted,
        'groups': _groups.map((group) => group.toJson()).toList(),
      };

  factory TaskController.fromJson(
    Map<String, dynamic> json, {
    String storageKey = _defaultStorageKey,
    List<TaskGroup>? defaultGroups,
  }) {
    final rawGroups = json['groups'];
    final groups = <TaskGroup>[];

    if (rawGroups is List) {
      for (final item in rawGroups) {
        if (item is Map) {
          groups.add(TaskGroup.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }

    final selectedIndex = (json['selectedIndex'] as num?)?.toInt() ?? 0;

    return TaskController(
      groups: groups,
      selectedIndex: selectedIndex,
      hidden: json['hidden'] == true,
      hideCompleted: json['hideCompleted'] == true,
      storageKey: storageKey,
      defaultGroups: defaultGroups,
    );
  }

  /// Lê o estado salvo. Em caso de qualquer problema, começa com [defaultGroups].
  static Future<TaskController> load({
    String storageKey = _defaultStorageKey,
    List<TaskGroup>? defaultGroups,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return TaskController(
          storageKey: storageKey,
          defaultGroups: defaultGroups,
        );
      }

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        return TaskController(
          storageKey: storageKey,
          defaultGroups: defaultGroups,
        );
      }

      return TaskController.fromJson(
        decoded,
        storageKey: storageKey,
        defaultGroups: defaultGroups,
      );
    } catch (_) {
      return TaskController(
        storageKey: storageKey,
        defaultGroups: defaultGroups,
      );
    }
  }

  /// Grava o estado atual no armazenamento (usado internamente a cada
  /// alteração e pelo onboarding ao concluir).
  Future<void> save() => _save();

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(storageKey, jsonEncode(toJson()));
    } catch (_) {
      // Sem persistência disponível, segue em memória.
    }
  }
}
