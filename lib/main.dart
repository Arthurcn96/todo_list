import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/login/login_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';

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

  runApp(MyApp(
    pessoalController: pessoalController,
    trabalhoController: trabalhoController,
    initialProfile: profile,
  ));
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.controller,
    this.pessoalController,
    this.trabalhoController,
    this.initialProfile,
  });

  final TaskController? controller;
  final TaskController? pessoalController;
  final TaskController? trabalhoController;
  final UserProfile? initialProfile;

  @override
  Widget build(BuildContext context) {
    final effectivePessoal =
        pessoalController ?? controller ?? TaskController();

    return MaterialApp(
      title: 'Todo List',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: initialProfile != null
          ? HomeScreen(
              userName: initialProfile!.name,
              photoBytes: initialProfile!.photoBytes,
              pessoalController: effectivePessoal,
              trabalhoController: trabalhoController,
            )
          : LoginScreen(controller: effectivePessoal),
    );
  }
}
