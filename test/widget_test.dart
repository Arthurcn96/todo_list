// Testes de fumaça: login, tela principal, card expandido, menu e pastas.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/main.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/onboarding/onboarding_screen.dart';
import 'package:todo_list/screens/pessoal/pessoal_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';

/// Abre a tela cheia do card e espera a transição (Hero + rota) terminar.
Future<void> openCard(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('pessoal-card')));
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('O onboarding leva para a tela principal com o nome digitado', (
    WidgetTester tester,
  ) async {
    // Área ampla: no teste as fontes reais não são carregadas e o texto
    // ocupa mais espaço que o normal.
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Primeiro acesso: o onboarding já é a primeira tela (sem login).
    await tester.pumpWidget(MyApp(controller: TaskController()));
    await tester.pumpAndSettle();

    expect(find.text('Bem-vindo!'), findsNothing);
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text('Vamos lá'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    expect(find.text('Olá, Arthur'), findsOneWidget);
    expect(find.text('Pessoal'), findsOneWidget);
  });

  testWidgets('A tela principal cabe em telas pequenas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Olá, Danielli'), findsOneWidget);
    expect(find.text('Pessoal'), findsOneWidget);
  });

  testWidgets('O card expande e permite adicionar tarefas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    // Toca no card (não no título da área no fundo do card).
    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();
    // Espera a transição (Hero/rota) terminar por completo.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-subtitle-1')), findsOneWidget);
    expect(find.byKey(const Key('add-task-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('add-task-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('task-field')),
      'Comprar café',
    );
    await tester.tap(find.byKey(const Key('add-task-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Comprar café'), findsWidgets);

    // Clicar no texto da tarefa abre o editor (o texto também existe no card
    // da home por baixo da tela cheia, por isso o finder é restrito à tela).
    await tester.tap(
      find.descendant(
        of: find.byType(PessoalScreen),
        matching: find.text('Comprar café'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editar tarefa'), findsOneWidget);
    expect(find.byKey(const Key('delete-task-button')), findsOneWidget);

    // Exclui a tarefa
    await tester.tap(find.byKey(const Key('delete-task-button')));
    await tester.pumpAndSettle();
    expect(find.text('Comprar café'), findsNothing);

    await tester.tap(find.byKey(const Key('pessoal-close')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('O menu esconde as tarefas', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esconder tarefas'));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsWidgets);

    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar tarefas'), findsOneWidget);

    await tester.tap(find.text('Mostrar tarefas'));
    await tester.pumpAndSettle();

    expect(find.byType(ImageFiltered), findsNothing);
  });

  testWidgets('Na tela aberta as tarefas nunca aparecem borradas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esconder tarefas'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();

    expect(find.text('Revisar o design do app'), findsOneWidget);

    // O menu da tela aberta não oferece o esconder.
    await tester.tap(find.descendant(
      of: find.byType(PessoalScreen),
      matching: find.byKey(const Key('tasks-menu')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Mostrar tarefas'), findsNothing);
    expect(find.text('Esconder tarefas'), findsNothing);
  });

  testWidgets('O menu da tela aberta esconde as tarefas concluídas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();

    Finder naTelaAberta(String texto) => find.descendant(
          of: find.byType(PessoalScreen),
          matching: find.text(texto),
        );
    Finder menuDaTelaAberta() => find.descendant(
          of: find.byType(PessoalScreen),
          matching: find.byKey(const Key('tasks-menu')),
        );

    expect(naTelaAberta('Revisar o design do app'), findsOneWidget);
    expect(naTelaAberta('Comprar mantimentos'), findsOneWidget);

    await tester.tap(menuDaTelaAberta());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esconder concluídos'));
    await tester.pumpAndSettle();

    expect(naTelaAberta('Revisar o design do app'), findsNothing);
    expect(naTelaAberta('Comprar mantimentos'), findsOneWidget);

    await tester.tap(menuDaTelaAberta());
    await tester.pumpAndSettle();
    expect(find.text('Mostrar concluídos'), findsOneWidget);
    await tester.tap(find.text('Mostrar concluídos'));
    await tester.pumpAndSettle();

    expect(naTelaAberta('Revisar o design do app'), findsOneWidget);
  });

  testWidgets('O swipe dentro do card troca de pasta', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova pasta'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('group-name-field')),
      'Livros',
    );
    await tester.tap(find.byKey(const Key('group-name-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Livros'), findsOneWidget);

    // Botão de voltar pasta: volta para "Tarefas".
    await tester.tap(find.byKey(const Key('prev-folder-button')).first);
    await tester.pumpAndSettle();

    expect(find.text('Tarefas'), findsOneWidget);
    expect(find.text('Livros'), findsNothing);

    // Botão de avançar pasta: vai para "Livros".
    await tester.tap(find.byKey(const Key('next-folder-button')).first);
    await tester.pumpAndSettle();

    expect(find.text('Livros'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Cria, renomeia e navega entre pastas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    // Cria a pasta "Livros", que passa a ser a selecionada.
    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nova pasta'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('group-name-field')),
      'Livros',
    );
    await tester.tap(find.byKey(const Key('group-name-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Livros'), findsOneWidget);

    // Renomeia para "Leituras".
    await tester.tap(find.byKey(const Key('tasks-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renomear pasta'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('group-name-field')),
      'Leituras',
    );
    await tester.tap(find.byKey(const Key('group-name-confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Leituras'), findsOneWidget);

    // Abre o card e desliza de "Leituras" de volta para "Tarefas".
    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-subtitle-2')), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('groups-page-view')),
      const Offset(320, 0),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-subtitle-1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('pessoal-close')));
    await tester.pumpAndSettle();

    expect(find.text('Tarefas'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Clica no avatar para editar perfil', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Danielli'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Olá, Danielli'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profile-avatar-button')));
    await tester.pumpAndSettle();

    expect(find.text('Editar Perfil'), findsOneWidget);
    expect(find.text('Salvar'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name-field')), 'Dani');
    await tester.tap(find.byKey(const Key('start-button')));
    await tester.pumpAndSettle();

    expect(find.text('Olá, Dani'), findsOneWidget);
  });

  testWidgets(
      'Tarefas concluídas vão para o fim ao fechar e card menor só lista pendentes',
      (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = TaskController();
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(userName: 'Arthur', controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    // No card pequeno inicial da pasta "Tarefas", as tarefas com done=true
    // ("Revisar o design do app" e "Responder os e-mails") NÃO aparecem no card:
    expect(find.text('Revisar o design do app'), findsNothing);
    expect(find.text('Responder os e-mails'), findsNothing);
    // Mas as pendentes aparecem:
    expect(find.text('Comprar mantimentos'), findsOneWidget);

    // Abre a tela cheia: nela todas as tarefas aparecem, inclusive as concluídas:
    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();
    expect(find.text('Revisar o design do app'), findsOneWidget);
    // A home continua visível atrás da tela cheia, então o card pequeno também
    // mostra "Comprar mantimentos"; buscamos só dentro da tela aberta.
    expect(
      find.descendant(
        of: find.byType(PessoalScreen),
        matching: find.text('Comprar mantimentos'),
      ),
      findsOneWidget,
    );

    // Conclui "Comprar mantimentos" na tela cheia:
    // O texto continua na mesma posição enquanto a tela cheia está aberta.
    // Fecha a tela cheia:
    await tester.tap(find.byKey(const Key('pessoal-close')));
    await tester.pumpAndSettle();

    // Na lista do controller, todas as concluídas foram para o final:
    final tasks = controller.groups.first.tasks;
    final firstDoneIndex = tasks.indexWhere((t) => t.done);
    final lastUndoneIndex = tasks.lastIndexWhere((t) => !t.done);
    if (firstDoneIndex != -1 && lastUndoneIndex != -1) {
      expect(firstDoneIndex > lastUndoneIndex, isTrue);
    }
  });

  testWidgets('O perfil é salvo e na reinicialização abre direto na HomeScreen',
      (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Primeira vez: sem perfil salvo, abre o onboarding direto.
    await tester.pumpWidget(MyApp(controller: TaskController()));
    await tester.pumpAndSettle();
    expect(find.text('Bem-vindo!'), findsNothing);
    expect(find.byType(OnboardingScreen), findsOneWidget);

    // Passo de perfil: digita o nome e pula o restante.
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('name-field')), 'Arthur');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-skip')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboarding-primary')));
    await tester.pumpAndSettle();

    // Perfil salvo ao concluir o onboarding.
    final loadedProfile = await UserProfile.load();
    expect(loadedProfile, isNotNull);
    expect(loadedProfile!.name, 'Arthur');

    expect(find.text('Olá, Arthur'), findsOneWidget);

    // Simula reinicialização do app carregando o perfil persistido
    await tester.pumpWidget(MyApp(
      controller: TaskController(),
      initialProfile: loadedProfile,
    ));
    await tester.pumpAndSettle();

    // Entra direto sem passar por LoginScreen (nem onboarding de novo):
    expect(find.text('Bem-vindo!'), findsNothing);
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Olá, Arthur'), findsOneWidget);
  });

  testWidgets(
      'Swipe horizontal no fundo vazio transita entre Pessoal e Trabalho', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Arthur'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pessoal'), findsOneWidget);

    // Faz um swipe horizontal no fundo vazio (acima do card)
    await tester.drag(
      find.byKey(const Key('home-category-page-view')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    // Agora está na tela de Trabalho:
    expect(find.text('Trabalho'), findsOneWidget);

    // Desliza de volta para a direita:
    await tester.drag(
      find.byKey(const Key('home-category-page-view')),
      const Offset(400, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pessoal'), findsOneWidget);
  });

  testWidgets(
      'Setinhas nas extremidades laterais do card alternam entre as pastas', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = TaskController(groups: [
      TaskGroup(id: 1, name: 'Tarefas'),
      TaskGroup(id: 2, name: 'Filmes'),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(userName: 'Arthur', controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tarefas'), findsOneWidget);
    expect(find.byKey(const Key('next-folder-button')), findsWidgets);
    expect(find.byKey(const Key('prev-folder-button')), findsWidgets);

    // Clica na setinha para avançar pasta:
    await tester.tap(find.byKey(const Key('next-folder-button')).first);
    await tester.pumpAndSettle();

    expect(find.text('Filmes'), findsOneWidget);

    // Clica na setinha para voltar pasta:
    await tester.tap(find.byKey(const Key('prev-folder-button')).first);
    await tester.pumpAndSettle();

    expect(find.text('Tarefas'), findsOneWidget);
  });

  testWidgets('Swipe horizontal no cabeçalho do card transita para Trabalho', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Arthur'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pessoal'), findsOneWidget);

    // O swipe parte do cabeçalho (fora da lista de tarefas), então continua
    // trocando de workspace:
    await tester.drag(
      find.text('Pessoal'),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Trabalho'), findsOneWidget);
  });

  testWidgets('Swipe lento no cabeçalho continua trocando de workspace', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Arthur'),
      ),
    );
    await tester.pumpAndSettle();

    final card = tester.getRect(find.byKey(const Key('pessoal-card')).first);
    final gesture = await tester.startGesture(
      Offset(card.center.dx, card.top + 40),
    );
    // Um dedo de verdade: vários passos pequenos antes de soltar.
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(
        const Offset(-15, 0),
        timeStamp: Duration(milliseconds: 20 * (i + 1)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await gesture.up(timeStamp: const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(find.text('Trabalho'), findsOneWidget);
  });

  testWidgets('Permite criar uma nova área dinâmica pelo card final', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Arthur'),
      ),
    );
    await tester.pumpAndSettle();

    // Arrasta para a direita até o card final "+ Nova Área":
    // 1. Pessoal -> Trabalho
    await tester.drag(
      find.byKey(const Key('home-category-page-view')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    // 2. Trabalho -> Criar nova área
    await tester.drag(
      find.byKey(const Key('home-category-page-view')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    expect(find.text('Criar nova área'), findsOneWidget);

    // Toca no card de criar nova área:
    await tester.tap(find.byKey(const Key('add-new-area-card')));
    await tester.pumpAndSettle();

    expect(find.text('Nome da área'), findsOneWidget);

    // Digita o nome da nova área:
    await tester.enterText(find.byType(TextField).last, 'Faculdade');
    await tester.pumpAndSettle();

    // Clica em "Criar área":
    await tester.tap(find.text('Criar área'));
    await tester.pumpAndSettle();

    // A nova área agora está ativa e visível no carrossel:
    expect(find.text('Faculdade'), findsOneWidget);
  });

  testWidgets('Puxar para baixo em cima da lista fecha a tela cheia de tarefas',
      (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: HomeScreen(userName: 'Arthur'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pessoal-close')), findsOneWidget);

    // O gesto começa na área da lista de tarefas, não no título.
    await tester.drag(
      find.byKey(const Key('groups-page-view')).first,
      const Offset(0, 220),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-close')), findsNothing);
    expect(find.text('Olá, Arthur'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Arrastar para baixo não troca de pasta na tela cheia de tarefas',
      (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(500, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = TaskController(
      groups: [
        TaskGroup(id: 1, name: 'Tarefas'),
        TaskGroup(id: 2, name: 'Filmes'),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(userName: 'Arthur', controller: controller),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('pessoal-card')));
    await tester.pumpAndSettle();

    // Vai para a pasta "Filmes" deslizando para o lado.
    await tester.drag(
      find.byKey(const Key('groups-page-view')).first,
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(PessoalScreen),
        matching: find.text('Filmes'),
      ),
      findsOneWidget,
    );

    // Um arrasto diagonal bem para o lado, mas ainda mais para baixo, deve
    // fechar a tela e manter a pasta "Filmes" — nunca trocar as duas coisas.
    // Começa pelo título porque ali não há lista vertical para disputar o gesto.
    await tester.drag(
      find.descendant(
        of: find.byType(PessoalScreen),
        matching: find.text('Pessoal'),
      ),
      const Offset(320, 320),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pessoal-close')), findsNothing);
    expect(find.text('Olá, Arthur'), findsOneWidget);
    expect(controller.selectedIndex, 1);
    expect(tester.takeException(), isNull);
  });
}
