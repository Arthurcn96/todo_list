import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/task.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/services/backup_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('exporta e lê de volta o backup do app', () async {
    final pessoal = TaskController(
      groups: [
        TaskGroup(
          id: 1,
          name: 'Tarefas',
          tasks: const [
            Task(id: 1, title: 'Comprar pão', done: false),
            Task(id: 2, title: 'Pagar conta', done: true),
          ],
        ),
      ],
      storageKey: AreaConfig.pessoal.storageKey,
    );
    final trabalho = TaskController(
      groups: [
        TaskGroup(
          id: 1,
          name: 'Projetos',
          tasks: const [Task(id: 1, title: 'Enviar relatório')],
        ),
      ],
      storageKey: AreaConfig.trabalho.storageKey,
    );
    final photo = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);

    final bytes = await BackupService.createArchive(
      userName: 'Arthur',
      photoBytes: photo,
      areas: AreaConfig.defaultAreas(),
      controllers: {
        AreaConfig.pessoal.id: pessoal,
        AreaConfig.trabalho.id: trabalho,
      },
    );

    final backup = await BackupService.readArchive(bytes);
    expect(backup.hasProfile, isTrue);
    expect(backup.userName, 'Arthur');
    expect(backup.photoBytes, photo);
    expect(backup.areas.map((area) => area.id), ['pessoal', 'trabalho']);
    expect(backup.taskCount, 3);
    expect(
      backup.controllerStates['pessoal']?['groups'][0]['tasks'][0]['title'],
      'Comprar pão',
    );
  });

  test('restaura o backup gravando prefs e perfil', () async {
    final controller = TaskController(
      groups: [
        TaskGroup(
          id: 1,
          name: 'Restaurada',
          tasks: const [Task(id: 1, title: 'Tarefa restaurada', done: true)],
        ),
      ],
      storageKey: AreaConfig.pessoal.storageKey,
    );

    final bytes = await BackupService.createArchive(
      userName: 'Dani',
      photoBytes: null,
      areas: [AreaConfig.pessoal],
      controllers: {AreaConfig.pessoal.id: controller},
    );

    await BackupService.apply(await BackupService.readArchive(bytes));

    final restored = await TaskController.load(
      storageKey: AreaConfig.pessoal.storageKey,
    );
    expect(restored.groups.single.name, 'Restaurada');
    expect(restored.groups.single.tasks.single.done, isTrue);

    final profile = await UserProfile.load();
    expect(profile?.name, 'Dani');
  });

  test('backup sem perfil não apaga o perfil atual', () async {
    await UserProfile.save(name: 'Atual', photoBytes: Uint8List.fromList([1]));

    final controller = TaskController(
      groups: [
        TaskGroup(
          id: 1,
          name: 'Assistir',
          tasks: const [Task(id: 1, title: 'Um filme')],
        ),
      ],
      storageKey: AreaConfig.pessoal.storageKey,
    );

    final payload = {
      'app': 'todo_list',
      'format': 1,
      'areas': [AreaConfig.pessoal.toJson()],
      'controllers': {AreaConfig.pessoal.id: controller.toJson()},
    };
    final archive = Archive()
      ..addFile(
          ArchiveFile.string('todo_list_backup.json', jsonEncode(payload)));

    final backup = await BackupService.readArchive(
      ZipEncoder().encodeBytes(archive),
    );
    expect(backup.hasProfile, isFalse);
    expect(backup.userName, isNull);

    await BackupService.apply(backup);

    final profile = await UserProfile.load();
    expect(profile?.name, 'Atual');
    expect(profile?.photoBytes, [1]);
  });

  test('rejeita um zip desconhecido', () async {
    final archive = Archive()
      ..addFile(ArchiveFile.string('leiame.txt', 'nada aqui'));

    expect(
      () => BackupService.readArchive(ZipEncoder().encodeBytes(archive)),
      throwsA(isA<BackupException>()),
    );
  });
}
