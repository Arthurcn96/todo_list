import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/onboarding/onboarding_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';
import 'package:todo_list/services/onboarding_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final pessoalController = await TaskController.load(
    defaultGroups: TaskController.defaultPessoalGroups(),
  );
  final trabalhoController = await TaskController.load(
    storageKey: TaskController.trabalhoStorageKey,
    defaultGroups: TaskController.defaultTrabalhoGroups(),
  );
  final profile = await UserProfile.load();
  final onboardingDone = await OnboardingProgress.isCompleted();

  runApp(MyApp(
    pessoalController: pessoalController,
    trabalhoController: trabalhoController,
    initialProfile: profile,
    onboardingCompleted: onboardingDone,
  ));
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.controller,
    this.pessoalController,
    this.trabalhoController,
    this.initialProfile,
    this.onboardingCompleted,
  });

  final TaskController? controller;
  final TaskController? pessoalController;
  final TaskController? trabalhoController;
  final UserProfile? initialProfile;

  /// Se `null`, é consultado o armazenamento em [OnboardingProgress].
  final bool? onboardingCompleted;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Todo List',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    final effectivePessoal =
        pessoalController ?? controller ?? TaskController();

    return FutureBuilder<bool>(
      future: onboardingCompleted != null
          ? Future.value(onboardingCompleted)
          : OnboardingProgress.isCompleted(),
      builder: (context, snapshot) {
        // Enquanto decide entre onboarding/home, mantém a tela vazia
        // com o fundo; é rápido (leitura de preferências).
        if (!snapshot.hasData) {
          return const ColoredBox(color: Color(0xFFFAF7F0));
        }
        final onboardingDone = snapshot.data!;

        // Sem perfil, ou com onboarding ainda incompleto (ex.: fechou o app
        // no meio): o onboarding é a tela inicial — ele mesmo pede nome/foto
        // no passo de perfil, sem tela de login separada.
        if (initialProfile == null || !onboardingDone) {
          return OnboardingScreen(
            controller: effectivePessoal,
            initialName: initialProfile?.name,
            initialPhotoBytes: initialProfile?.photoBytes,
          );
        }

        return HomeScreen(
          userName: initialProfile!.name,
          photoBytes: initialProfile!.photoBytes,
          pessoalController: effectivePessoal,
          trabalhoController: trabalhoController,
        );
      },
    );
  }
}
