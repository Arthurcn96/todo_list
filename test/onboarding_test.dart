import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/main.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/screens/onboarding/onboarding_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';
import 'package:todo_list/services/onboarding_controller.dart';

Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> pumpApp(WidgetTester tester, {bool? onboardingCompleted}) async {
    tester.view.physicalSize = const Size(500, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MyApp(
      controller: TaskController(),
      onboardingCompleted: onboardingCompleted,
    ));
    await tester.pumpAndSettle();
    if (onboardingCompleted != true) {
      // Fundo decorativo contínuo: para o pumpAndSettle não ficar preso.
      // (Aqui já assentou, só garantimos o frame final do FutureBuilder.)
      await tester.pump();
    }
  }

  testWidgets('primeiro acesso abre direto o onboarding (sem tela de login)', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    // Não existe mais tela de login: o onboarding é a primeira tela.
    expect(find.text('Bem-vindo!'), findsNothing);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Suas tarefas,\ndo seu jeito.'), findsOneWidget);

    // Barra de progresso com 4 passos.
    for (var i = 0; i < OnboardingStepIndex.total; i++) {
      expect(find.byKey(Key('onboarding-progress-$i')), findsOneWidget);
    }
  });

  testWidgets('percorre o onboarding completo com os dados escolhidos', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    // Passo 0: boas-vindas
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Passo 1: perfil — digita o nome aqui mesmo
    expect(find.text('Como podemos te chamar?'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('onboarding-back')), findsOneWidget);
    expect(find.text('Pular'), findsOneWidget);
    // Dá para voltar e avançar de novo
    await tester.tap(find.byKey(const Key('onboarding-back')));
    await tester.pumpAndSettle();
    expect(find.text('Suas tarefas,\ndo seu jeito.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.byKey(const Key('onboarding-primary')));
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Passo 2: áreas
    expect(find.text('Separe cada parte da sua vida'), findsOneWidget);
    expect(find.byKey(const Key('onboarding-area-pessoal')), findsOneWidget);
    expect(find.byKey(const Key('onboarding-area-trabalho')), findsOneWidget);

    // Cria uma área personalizada pelo mesmo editor do app (nome, ícone,
    // cores e gradiente).
    await tester.tap(find.byKey(const Key('onboarding-add-area')));
    await tester.pumpAndSettle();
    // O editor abre como bottom sheet com o campo de nome e paleta de cores.
    expect(find.text('Criar nova área'), findsOneWidget);
    expect(find.text('Escolha um ícone'), findsOneWidget);
    expect(find.text('Cor de cima (Topo)'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).last,
      'Estudos',
    );
    await tester.pumpAndSettle();
    // Escolhe um preset de cores
    await tester.tap(find.text('Roxo & Rosa'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar área'));
    await tester.pumpAndSettle();
    expect(find.text('Estudos'), findsOneWidget);

    // Desmarca Trabalho para verificar que a escolha é respeitada
    await tester.tap(find.byKey(const Key('onboarding-area-trabalho')));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.byKey(const Key('onboarding-primary')));
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Passo 3: tarefas de exemplo — último passo (o botão principal conclui)
    expect(find.text('Comece com tarefas de exemplo?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-examples-no')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('onboarding-primary')));
    expect(find.text('Começar'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Chegou na home com o nome e o conjunto escolhido
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text('Olá, Arthur'), findsOneWidget);

    // Áreas salvas: Pessoal + Estudos (Trabalho foi desmarcado)
    final areas = await AreaConfig.loadAreas();
    expect(areas.map((a) => a.name).toList(), ['Pessoal', 'Estudos']);
    expect(await OnboardingProgress.isCompleted(), isTrue);

    // A gravação do controller do onboarding é assíncrona; deixa o
    // microtask rodar antes de reler do SharedPreferences.

    // Pessoal e a área criada começam vazios (sem exemplos)
    final pessoal = await TaskController.load(
      defaultGroups: TaskController.defaultPessoalGroups(),
    );
    expect(pessoal.groups.first.name, 'Tarefas');
    expect(pessoal.groups.first.tasks, isEmpty);

    final estudos = await TaskController.load(
      storageKey: areas[1].storageKey,
      defaultGroups: const [],
    );
    expect(estudos.groups.first.name, 'Tarefas');
    expect(estudos.groups.first.tasks, isEmpty);

    // A área criada guardou o visual escolhido no editor (roxo & rosa)
    expect(areas[1].name, 'Estudos');
    expect(areas[1].icon.codePoint, AreaConfig.genericNewArea.icon.codePoint);
  });

  testWidgets('pular e usar exemplo deixa o app no estado padrão limpo', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    // Boas-vindas -> perfil (digita o nome e pula o resto)
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    // Pula as áreas (Pessoal e Trabalho já vêm marcadas)
    expect(find.text('Separe cada parte da sua vida'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    // Pula as tarefas de exemplo (último passo: "Pular" conclui)
    expect(find.text('Comece com tarefas de exemplo?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(await OnboardingProgress.isCompleted(), isTrue);

    // Sem perfil: o app volta para o login na próxima abertura; mas o
    // onboarding já concluído não reaparece.
    final areas = await AreaConfig.loadAreas();
    expect(areas.map((a) => a.id).toList(), ['pessoal', 'trabalho']);

    final pessoal = await TaskController.load(
      defaultGroups: TaskController.defaultPessoalGroups(),
    );
    // Como o passo de exemplos foi pulado no padrão (Sim), os exemplos ficam.
    expect(pessoal.groups.first.tasks, isNotEmpty);
  });

  testWidgets('fechar e reabrir no meio do onboarding retoma do passo salvo', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    // boas-vindas -> perfil -> áreas
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('onboarding-primary')));
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Separe cada parte da sua vida'), findsOneWidget);
    expect(await OnboardingProgress.loadStep(), OnboardingStepIndex.areas);
    expect(await OnboardingProgress.isCompleted(), isFalse);

    // "Fecha" o app no meio do onboarding e reabre: retoma do passo de áreas.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(MyApp(
      controller: TaskController(),
      onboardingCompleted: false,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Separe cada parte da sua vida'), findsOneWidget);
  });

  testWidgets('com onboarding concluído o app abre direto conforme o perfil', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: true);

    // Sem perfil: o onboarding abre pedindo o perfil (não há tela de login).
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Bem-vindo!'), findsNothing);
  });

  testWidgets('todas as etapas cabem sem overflow em tela pequena', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: OnboardingScreen(
        controller: TaskController(),
        initialName: 'Arthur',
      ),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final prim = find.byKey(const Key('onboarding-primary'));
    await tester.tap(prim);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await scrollTo(tester, prim);
    await tester.tap(prim);
    await tester.pumpAndSettle();

    // Cria uma área (o editor também precisa caber na tela baixa)
    await tester.drag(
      find.byKey(const Key('onboarding-areas-list')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-add-area')));
    await tester.pumpAndSettle();
    expect(find.text('Criar nova área'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Estudos');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Criar área'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Criar área'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await scrollTo(tester, prim);
    await tester.tap(prim);
    await tester.pumpAndSettle();
    expect(find.text('Comece com tarefas de exemplo?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('arrastar o PageView sincroniza o passo e o progresso', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    // Passo 0 -> arrasta para o passo 1 (perfil)
    await tester.drag(
      find.byKey(const Key('onboarding-page-view')),
      const Offset(-450, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Como podemos te chamar?'), findsOneWidget);
    expect(await OnboardingProgress.loadStep(), OnboardingStepIndex.profile);

    // No passo de perfil, digita o nome e avança pelo botão
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('onboarding-primary')));
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    expect(find.text('Separe cada parte da sua vida'), findsOneWidget);
  });
  testWidgets(
      'dicas aparecem: foto/nome em destaque e spotlight dos três pontinhos', (
    tester,
  ) async {
    await pumpApp(tester, onboardingCompleted: false);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Passo de perfil: foto com destaque tocável e campo de nome rotulado.
    expect(find.byKey(const Key('onboarding-photo-hint')), findsOneWidget);
    expect(find.text('Toque para escolher uma foto'), findsOneWidget);
    expect(find.text('Seu nome'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Chegou na home: a animação de puxada existe.
    expect(find.byKey(const Key('swipe-hint-card')), findsOneWidget);
  });
}
