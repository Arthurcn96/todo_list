import 'package:todo_list/models/task.dart';

/// Uma pasta de tarefas. Tudo continua sendo "Pessoal"; as pastas apenas
/// separam os assuntos (livros, compras, etc.).
class TaskGroup {
  TaskGroup({
    required this.id,
    required this.name,
    List<Task>? tasks,
  }) : tasks = List.of(tasks ?? const <Task>[]);

  final int id;
  String name;
  final List<Task> tasks;

  factory TaskGroup.fromJson(Map<String, dynamic> json) {
    final rawTasks = json['tasks'];

    return TaskGroup(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? 'Pessoal',
      tasks: rawTasks is List
          ? rawTasks
              .whereType<Map>()
              .map((item) => Task.fromJson(Map<String, dynamic>.from(item)))
              .toList()
          : const <Task>[],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tasks': tasks.map((task) => task.toJson()).toList(),
      };
}
