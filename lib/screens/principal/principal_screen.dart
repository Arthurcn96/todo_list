import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/profile/profile_screen.dart';
import 'package:todo_list/widgets/area_edit_sheet.dart';
import 'package:todo_list/widgets/tutorial_overlay.dart';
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
    this.showSwipeHint = false,
  });

  final String userName;
  final Uint8List? photoBytes;

  /// Controllers específicos para retrocompatibilidade.
  final TaskController? controller;
  final TaskController? pessoalController;
  final TaskController? trabalhoController;

  final List<AreaConfig>? initialAreas;
  final Map<String, TaskController>? initialControllers;

  /// Mostra uma dica leve de que o card pode ser puxado para o lado (troca de
  /// área). Usado uma vez, ao chegar da primeira configuração (onboarding).
  final bool showSwipeHint;

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen> {
  late List<AreaConfig> _areas;
  final Map<String, TaskController> _controllers = {};
  final Set<String> _externallyManagedControllers = {};

  late final PageController _categoryPageController = PageController();

  /// Área "ativa" (arredondada) durante o carrossel. Só muda no meio da
  /// transição, para a saudação não reconstruir a cada pixel do arrasto.
  final ValueNotifier<int> _activeAreaIndex = ValueNotifier<int>(0);

  late String _currentUserName = widget.userName;
  late Uint8List? _currentPhotoBytes = widget.photoBytes;

  /// Chaves globais para a dica guiada localizar o card, o menu e a foto.
  final Map<String, GlobalKey> _cardKeys = {};
  final Map<String, GlobalKey> _detailMenuKeys = {};
  final Map<String, GlobalKey> _menuKeys = {};
  final GlobalKey _avatarKey = GlobalKey();

  GlobalKey _cardKeyFor(String areaId) =>
      _cardKeys.putIfAbsent(areaId, () => GlobalKey());
  GlobalKey _detailMenuKeyFor(String areaId) =>
      _detailMenuKeys.putIfAbsent(areaId, () => GlobalKey());
  GlobalKey _menuKeyFor(String areaId) =>
      _menuKeys.putIfAbsent(areaId, () => GlobalKey());

  @override
  void initState() {
    super.initState();
    _categoryPageController.addListener(_onCategoryScroll);
    _initAreasAndControllers();
    if (widget.showSwipeHint) {
      // Chegou do onboarding: depois do card se mover, mostra o spotlight
      // explicando os três pontinhos e a foto do perfil.
      WidgetsBinding.instance.addPostFrameCallback((_) => _playGuidedTips());
    }
  }

  bool _guidedTipsPlayed = false;

  static bool get _isTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Future<void> _playGuidedTips() async {
    if (_guidedTipsPlayed || !mounted) return;
    _guidedTipsPlayed = true;
    // A partir daqui, o primeiro toque na foto abre o perfil já com a dica
    // guiada (spotlight na foto/nome e no backup).
    _showProfileTutorial = true;
    if (_isTest) return;
    // 1) Espera a animação de puxar o card para a esquerda terminar.
    await Future<void>.delayed(const Duration(milliseconds: 2300));
    if (!mounted) return;

    final firstAreaId = _areas.isNotEmpty ? _areas.first.id : 'pessoal';
    final cardKey = _cardKeyFor(firstAreaId);

    // 2) Spotlight no card inteiro (recorte retangular), com o texto na parte
    // escura abaixo: "Você pode arrastar para a esquerda para ver seus outros
    // workspaces."
    await SpotlightOverlay.show(
      context,
      steps: [
        SpotlightStep(
          targetKey: cardKey,
          title: 'Deslize para o lado',
          message: 'Você pode arrastar para a esquerda para ver seus outros '
              'workspaces.',
          shape: SpotlightShape.rect,
          cta: 'Entendi',
        ),
      ],
    );
    if (!mounted) return;

    // 3) Em seguida, o spotlight na foto do perfil (com destaque circular).
    await SpotlightOverlay.show(
      context,
      steps: [
        SpotlightStep(
          targetKey: _avatarKey,
          title: 'Sua foto e suas configurações',
          message: 'Toque na sua foto para abrir suas configurações: nome, '
              'foto e backup em .zip.',
          cta: 'Abrir configurações',
          onTargetTap: _openEditProfile,
        ),
      ],
    );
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
          defaultGroups: _defaultGroupsFor(area),
        );
        if (mounted) {
          setState(() {
            _controllers[area.id] = ctrl;
          });
        }
      }
    }
  }

  List<TaskGroup> _defaultGroupsFor(AreaConfig area) {
    if (area.id == 'pessoal') return TaskController.defaultPessoalGroups();
    if (area.id == 'trabalho') return TaskController.defaultTrabalhoGroups();
    return [
      TaskGroup(
        id: 1,
        name: 'Tarefas',
        tasks: const [],
      ),
    ];
  }

  void _onCategoryScroll() {
    if (!mounted || !_categoryPageController.hasClients) return;

    final page = _categoryPageController.page ?? 0.0;
    final index = page.round().clamp(0, _areas.length);
    if (_activeAreaIndex.value != index) {
      _activeAreaIndex.value = index;
    }
  }

  @override
  void dispose() {
    _categoryPageController.removeListener(_onCategoryScroll);
    _categoryPageController.dispose();
    _activeAreaIndex.dispose();

    // Descarta apenas controllers criados internamente
    for (final entry in _controllers.entries) {
      if (!_externallyManagedControllers.contains(entry.key)) {
        entry.value.dispose();
      }
    }
    super.dispose();
  }

  /// Primeira abertura do perfil depois do onboarding: mostra a dica guiada
  /// com spotlight na foto/nome e no backup.
  bool _showProfileTutorial = false;

  /// Primeiro toque na foto: abre o perfil já com a dica guiada (spotlight
  /// em foto/nome e backup). Depois disso, toques normais abrem o perfil.
  bool _handleFirstAvatarTap() {
    if (!_showProfileTutorial) return false;
    _openEditProfile();
    return true;
  }

  Future<void> _openEditProfile() async {
    final showTutorial = _showProfileTutorial;
    _showProfileTutorial = false;
    final result = await Navigator.of(context).push<ProfileEditResult>(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(
          userName: _currentUserName,
          photoBytes: _currentPhotoBytes,
          areas: List.of(_areas),
          controllers: _controllers,
          showTutorial: showTutorial,
        ),
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _currentUserName = result.name;
      _currentPhotoBytes = result.photoBytes;
    });

    if (result.restoredBackup) {
      await _reloadAfterRestore();
    }
  }

  /// Depois de restaurar um backup, recarrega áreas e controllers do
  /// armazenamento, descartando os antigos.
  Future<void> _reloadAfterRestore() async {
    final profile = await UserProfile.load();
    final areas = await AreaConfig.loadAreas();

    final controllers = <String, TaskController>{};
    for (final area in areas) {
      controllers[area.id] = await TaskController.load(
        storageKey: area.storageKey,
        defaultGroups: _defaultGroupsFor(area),
      );
    }

    if (!mounted) {
      for (final controller in controllers.values) {
        controller.dispose();
      }
      return;
    }

    for (final entry in _controllers.entries) {
      if (!_externallyManagedControllers.contains(entry.key)) {
        entry.value.dispose();
      }
    }

    setState(() {
      _areas = areas;
      _controllers
        ..clear()
        ..addAll(controllers);
      _externallyManagedControllers.clear();
      _activeAreaIndex.value = 0;
      if (profile != null) {
        _currentUserName = profile.name;
        _currentPhotoBytes = profile.photoBytes;
      }
    });

    if (_categoryPageController.hasClients) {
      _categoryPageController.jumpToPage(0);
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup restaurado com sucesso.')),
    );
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

    final content = Stack(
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
              activeAreaIndex: _activeAreaIndex,
              onTapAvatar: _openEditProfile,
              onFirstAvatarTap: _handleFirstAvatarTap,
              onAddNewArea: _openCreateArea,
              onEditArea: _openEditArea,
              showSwipeHint: widget.showSwipeHint,
              cardKeyBuilder: _cardKeyFor,
              detailMenuKeyBuilder: _detailMenuKeyFor,
              menuKeyBuilder: _menuKeyFor,
              avatarKey: _avatarKey,
            ),
          ),
        ),
      ],
    );

    // Só o gradiente de fundo acompanha o dedo. Ele repinta numa camada
    // própria, sem reconstruir nem repintar o conteúdo (cards, PageView).
    return Stack(
      children: [
        Positioned.fill(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _categoryPageController,
              builder: (context, _) {
                final maxIndex = colorsTop.length - 1;
                final value = _categoryPageController.hasClients
                    ? (_categoryPageController.page ?? 0.0)
                    : 0.0;
                final page = value.clamp(0.0, maxIndex.toDouble());
                final baseIndex = page.floor().clamp(0, maxIndex);
                final nextIndex = (baseIndex + 1).clamp(0, maxIndex);
                final t = (page - baseIndex).clamp(0.0, 1.0);

                final topColor =
                    Color.lerp(colorsTop[baseIndex], colorsTop[nextIndex], t)!;
                final bottomColor = Color.lerp(
                    colorsBottom[baseIndex], colorsBottom[nextIndex], t)!;

                return DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [topColor, bottomColor],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        content,
      ],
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
