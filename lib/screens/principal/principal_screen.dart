import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/screens/login/login_screen.dart';
import 'package:todo_list/widgets/area_edit_sheet.dart';
import 'components/Body.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.userName,
    this.photoBytes,
    this.controller,
    this.pessoalController,
    this.trabalhoController,
    this.initialAreas,
    this.initialControllers,
  });

  final String userName;
  final Uint8List? photoBytes;

  /// Controllers específicos para retrocompatibilidade.
  final TaskController? controller;
  final TaskController? pessoalController;
  final TaskController? trabalhoController;

  final List<AreaConfig>? initialAreas;
  final Map<String, TaskController>? initialControllers;

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  late List<AreaConfig> _areas;
  final Map<String, TaskController> _controllers = {};
  final Set<String> _externallyManagedControllers = {};

  late final PageController _categoryPageController = PageController();
  double _categoryPageOffset = 0.0;

  late String _currentUserName = widget.userName;
  late Uint8List? _currentPhotoBytes = widget.photoBytes;

  @override
  void initState() {
    super.initState();
    _categoryPageController.addListener(_onCategoryScroll);
    _initAreasAndControllers();
  }

  void _initAreasAndControllers() {
    _areas = widget.initialAreas != null
        ? List.of(widget.initialAreas!)
        : AreaConfig.defaultAreas();

    // Controllers fornecidos externamente (testes / main)
    final pessoal = widget.pessoalController ?? widget.controller;
    if (pessoal != null) {
      _controllers['pessoal'] = pessoal;
      _externallyManagedControllers.add('pessoal');
    }

    if (widget.trabalhoController != null) {
      _controllers['trabalho'] = widget.trabalhoController!;
      _externallyManagedControllers.add('trabalho');
    }

    if (widget.initialControllers != null) {
      _controllers.addAll(widget.initialControllers!);
      _externallyManagedControllers.addAll(widget.initialControllers!.keys);
    }

    _loadSavedAreasAndControllers();
  }

  Future<void> _loadSavedAreasAndControllers() async {
    if (widget.initialAreas == null) {
      final savedAreas = await AreaConfig.loadAreas();
      if (mounted) {
        setState(() {
          _areas = savedAreas;
        });
      }
    }

    // Inicializa controllers para cada área se ainda não existirem:
    for (final area in _areas) {
      if (!_controllers.containsKey(area.id)) {
        final ctrl = await TaskController.load(
          storageKey: area.storageKey,
          defaultGroups: area.id == 'pessoal'
              ? TaskController.defaultPessoalGroups()
              : area.id == 'trabalho'
                  ? TaskController.defaultTrabalhoGroups()
                  : [
                      TaskGroup(
                        id: 1,
                        name: 'Tarefas',
                        tasks: const [],
                      ),
                    ],
        );
        if (mounted) {
          setState(() {
            _controllers[area.id] = ctrl;
          });
        }
      }
    }
  }

  void _onCategoryScroll() {
    if (!mounted) return;
    setState(() {
      _categoryPageOffset = _categoryPageController.page ?? 0.0;
    });
  }

  @override
  void dispose() {
    _categoryPageController.removeListener(_onCategoryScroll);
    _categoryPageController.dispose();

    // Descarta apenas controllers criados internamente
    for (final entry in _controllers.entries) {
      if (!_externallyManagedControllers.contains(entry.key)) {
        entry.value.dispose();
      }
    }
    super.dispose();
  }

  Future<void> _openEditProfile() async {
    final firstController = _controllers.values.firstOrNull ?? TaskController();

    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          controller: firstController,
          initialName: _currentUserName,
          initialPhotoBytes: _currentPhotoBytes,
          isEditing: true,
        ),
      ),
    );

    if (result != null && mounted) {
      setState(() {
        _currentUserName = result['userName'] as String;
        _currentPhotoBytes = result['photoBytes'] as Uint8List?;
      });
    }
  }

  Future<void> _openCreateArea() async {
    final result = await AreaEditSheet.show(context);
    if (result is! AreaEditSave || !mounted) return;

    final newArea = result.area;
    final newController = await TaskController.load(
      storageKey: newArea.storageKey,
      defaultGroups: [
        TaskGroup(
          id: 1,
          name: 'Tarefas',
          tasks: const [],
        ),
      ],
    );

    setState(() {
      _areas.add(newArea);
      _controllers[newArea.id] = newController;
    });

    await AreaConfig.saveAreas(_areas);

    // Desliza suavemente para a nova área recém-criada
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_categoryPageController.hasClients) {
        final targetPage = _areas.length - 1;
        _categoryPageController.animateToPage(
          targetPage,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _openEditArea(AreaConfig area) async {
    final result = await AreaEditSheet.show(
      context,
      initialArea: area,
      canDelete: _areas.length > 1,
    );

    if (!mounted) return;

    if (result is AreaEditSave) {
      final updated = result.area;
      final index = _areas.indexWhere((a) => a.id == area.id);
      if (index != -1) {
        setState(() {
          _areas[index] = updated;
        });
        await AreaConfig.saveAreas(_areas);
      }
    } else if (result is AreaEditDelete) {
      final index = _areas.indexWhere((a) => a.id == area.id);
      if (index != -1) {
        final removedArea = _areas.removeAt(index);
        final removedCtrl = _controllers.remove(removedArea.id);
        if (!_externallyManagedControllers.contains(removedArea.id)) {
          removedCtrl?.dispose();
        }

        setState(() {});
        await AreaConfig.saveAreas(_areas);

        // Ajusta o carrossel se necessário
        if (_categoryPageController.hasClients) {
          final currentPage = _categoryPageController.page?.round() ?? 0;
          if (currentPage >= _areas.length) {
            _categoryPageController.jumpToPage(_areas.length - 1);
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ));

    // Cores para interpolação: cada área + o cinza neutro do card "Criar nova área"
    final colorsTop = [
      ..._areas.map((a) => a.primaryColor),
      const Color(0xff8a9ba8),
    ];
    final colorsBottom = [
      ..._areas.map((a) => a.secondaryColor),
      const Color(0xff485563),
    ];

    final maxIndex = colorsTop.length - 1;
    final page = _categoryPageOffset.clamp(0.0, maxIndex.toDouble());
    final baseIndex = page.floor().clamp(0, maxIndex);
    final nextIndex = (baseIndex + 1).clamp(0, maxIndex);
    final t = (page - baseIndex).clamp(0.0, 1.0);

    final topColor = Color.lerp(colorsTop[baseIndex], colorsTop[nextIndex], t)!;
    final bottomColor =
        Color.lerp(colorsBottom[baseIndex], colorsBottom[nextIndex], t)!;

    final backgroundGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [topColor, bottomColor],
    );

    return Container(
      decoration: BoxDecoration(
        gradient: backgroundGradient,
      ),
      child: Stack(
        children: [
          const Positioned(
            top: -120,
            right: -90,
            child: _Glow(size: 300, color: Colors.white),
          ),
          const Positioned(
            bottom: -60,
            left: -130,
            child: _Glow(size: 320, color: Colors.white),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: Body(
                userName: _currentUserName,
                photoBytes: _currentPhotoBytes,
                areas: _areas,
                controllers: _controllers,
                categoryPageController: _categoryPageController,
                categoryPageOffset: _categoryPageOffset,
                onTapAvatar: _openEditProfile,
                onAddNewArea: _openCreateArea,
                onEditArea: _openEditArea,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.22),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}
