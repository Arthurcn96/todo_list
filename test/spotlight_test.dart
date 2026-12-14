import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';
import 'package:todo_list/screens/profile/profile_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Map<String, TaskController> controllers() => {
        'pessoal': TaskController(groups: [TaskGroup(id: 1, name: 'Tarefas')]),
        'trabalho': TaskController(groups: [TaskGroup(id: 1, name: 'Tarefas')]),
      };

  testWidgets('dica puxa o card só um pouco para a esquerda (mostra o outro)', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        userName: 'Arthur',
        initialAreas: AreaConfig.defaultAreas(),
        initialControllers: controllers(),
        showSwipeHint: true,
      ),
    ));
    await tester.pump();
    double maxDx = 0;
    double minDx = 0;
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      final t = find.byKey(const Key('swipe-hint-card'));
      if (t.evaluate().isEmpty) continue;
      final tx = tester.widget<Transform>(t.first).transform.getTranslation().x;
      if (tx > maxDx) maxDx = tx;
      if (tx < minDx) minDx = tx;
    }
    // ~24% da largura para a ESQUERDA (≈-94 px): o próximo card (à direita)
    // aparece na borda.
    expect(maxDx, lessThan(0.5));
    expect(minDx, lessThan(-60));
    expect(minDx, greaterThan(-140));
  });

  testWidgets('spotlight do perfil mostra foto e backup', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: ProfileScreen(
        userName: 'Arthur',
        areas: AreaConfig.defaultAreas(),
        controllers: controllers(),
        showTutorial: true,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('spotlight-painter')), findsOneWidget);
    expect(find.byKey(const Key('spotlight-target')), findsOneWidget);
    expect(find.text('Sua foto e seu nome'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spotlight-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Backup em .zip'), findsOneWidget);

    await tester.tap(find.byKey(const Key('spotlight-primary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('spotlight-painter')), findsNothing);
    expect(find.text('Editar Perfil'), findsOneWidget);
  });

  testWidgets('spotlight do perfil cabe em tela pequena sem overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: HomeScreen(
        userName: 'Arthur',
        initialAreas: AreaConfig.defaultAreas(),
        initialControllers: controllers(),
        showSwipeHint: true,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar-button')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('spotlight-primary')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Backup em .zip'), findsOneWidget);
  });
}
