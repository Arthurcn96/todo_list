import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/login/photo_crop_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';
import 'package:todo_list/widgets/area_edit_sheet.dart';
import 'package:todo_list/services/onboarding_controller.dart';

/// Onboarding completo do app (estilo Duolingo):
/// apresentação → personalização → criação da primeira tarefa.
///
/// Todo passo tem um caminho de "pular" ou uma ação que o conclui, e o último
/// passo começa a usar o app com o que foi montado aqui (perfil, áreas e a
/// primeira tarefa). Os passos e o progresso interno são registrados em
/// [onStepChanged] para o [OnboardingProgress] (que controla qual tela abrir).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.controller,
    this.initialName,
    this.initialPhotoBytes,
    this.onStepChanged,
  });

  /// Controller da área Pessoal (usado como fallback quando o onboarding é
  /// aberto antes de o perfil existir).
  final TaskController controller;
  final String? initialName;
  final Uint8List? initialPhotoBytes;

  /// Chamado a cada avanço no onboarding, com o índice do passo atual
  /// (0-based). Permite salvar o progresso para retomar do ponto.
  final ValueChanged<int>? onStepChanged;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _pageController;

  /// Índice da página atual do [PageController].
  int _page = OnboardingStepIndex.welcome;

  /// O passo atual já foi concluído (destrava o botão principal).
  bool _stepDone = false;

  // Passo 1 — perfil
  final TextEditingController _nameController = TextEditingController();
  Uint8List? _photoBytes;

  // Passo 2 — áreas
  late List<AreaConfig> _areas = AreaConfig.defaultAreas();
  late final Set<String> _selectedAreaIds = _areas.map((a) => a.id).toSet();

  // Passo 3 — tarefas
  late bool _includeExamples = true;

  bool _pickingPhoto = false;
  bool _finishing = false;

  int get _pageCount => OnboardingStepIndex.total;

  bool get _isLastStep => _page == _pageCount - 1;

  /// Anel pulsante da foto: só anima enquanto o passo de perfil está visível
  /// (parado fora dele, e nunca em testes, para não prender o pumpAndSettle).
  bool get _pulsePhoto =>
      _page == OnboardingStepIndex.profile && !_isTestEnvironment;

  /// `true` quando rodando sob `flutter_test` (o binding é o de teste).
  static bool get _isTestEnvironment =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: OnboardingStepIndex.welcome);
    _nameController.text = widget.initialName ?? '';
    _photoBytes = widget.initialPhotoBytes;
    _nameController.addListener(_onNameChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _resumeIfNeeded());
    // Retomando com perfil já salvo: o passo 1 (perfil) já começa liberado.
    _stepDone = _isStepSatisfied(_page);
  }

  void _onNameChanged() {
    final ready = _isStepSatisfied(_page);
    if (ready != _stepDone) setState(() => _stepDone = ready);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Navegação
  // ---------------------------------------------------------------------------

  /// O passo de boas-vindas está sempre liberado; os demais só avançam com o
  /// passo concluído (o `_stepDone` reflete o passo atual).
  bool get _canAdvance => _page == OnboardingStepIndex.welcome || _stepDone;

  /// Registra o passo atual (topo, botões e progresso) e salva o progresso.
  /// O [_page] é a fonte da verdade; o PageView só acompanha.
  void _commitPage(int page) {
    final target = page.clamp(0, _pageCount - 1);
    if (target == _page) return;
    setState(() {
      _page = target;
      _stepDone = _isStepSatisfied(target);
    });
    if (_pageController.hasClients &&
        (_pageController.page?.round() ?? target) != target) {
      _pageController.jumpToPage(target);
    }
    _saveProgress(target);
  }

  Future<void> _saveProgress(int page) async {
    widget.onStepChanged?.call(page);
    await OnboardingProgress.saveStep(page);
  }

  /// Retoma o onboarding a partir do último passo salvo (ex.: o app fechou
  /// no meio do fluxo). O passo é o estado inicial do PageView para o
  /// primeiro frame já sair na página certa.
  Future<void> _resumeIfNeeded() async {
    final saved = await OnboardingProgress.loadStep();
    if (!mounted || saved == null || saved <= 0) return;
    if (saved >= _pageCount) return;
    if (_pageController.hasClients && _pageController.page == 0) {
      _pageController.jumpToPage(saved);
    }
    if (_page != saved) {
      setState(() {
        _page = saved;
        _stepDone = _isStepSatisfied(saved);
      });
    }
  }

  bool _isStepSatisfied(int page) {
    switch (page) {
      case OnboardingStepIndex.welcome:
        return true;
      case OnboardingStepIndex.profile:
        return _nameController.text.trim().isNotEmpty;
      case OnboardingStepIndex.areas:
        return _selectedAreaIds.isNotEmpty;
      default:
        return true;
    }
  }

  void _onBack() {
    if (_page == 0) {
      // Na primeira tela: se veio empilhada (prévia de testes), fecha.
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
      return;
    }
    _commitPage(_page - 1);
  }

  bool get _canGoBack => _page != 0 || Navigator.of(context).canPop();

  void _next() {
    if (!_canAdvance) return;
    if (_isLastStep) {
      _finish();
      return;
    }
    if (_page == OnboardingStepIndex.profile) {
      FocusScope.of(context).unfocus();
    }
    // Sem animação no PageView: o estado (nome, foto, etc.) é aplicado no
    // mesmo frame, sem transição intermediária com o layout de outro passo.
    _commitPage(_page + 1);
  }

  void _skip() {
    if (_isLastStep) {
      _finish();
      return;
    }
    _commitPage(_page + 1);
  }

  // ---------------------------------------------------------------------------
  // Ações de cada passo
  // ---------------------------------------------------------------------------

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final file = await picked.readAsBytes();
      if (!mounted) return;
      final cropped = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => PhotoCropScreen(imageBytes: file),
        ),
      );
      if (!mounted || cropped == null) return;
      setState(() => _photoBytes = cropped);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível carregar a foto.')),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  void _toggleArea(AreaConfig area) {
    setState(() {
      if (_selectedAreaIds.contains(area.id)) {
        if (_selectedAreaIds.length > 1) {
          _selectedAreaIds.remove(area.id);
        }
      } else {
        _selectedAreaIds.add(area.id);
      }
      _stepDone = _selectedAreaIds.isNotEmpty;
    });
  }

  /// Abre o mesmo editor de área usado no app (nome, ícone, cores e
  /// gradientes) para criar uma área já personalizada pelo onboarding.
  Future<void> _addCustomArea() async {
    final result = await AreaEditSheet.show(context);
    if (result is! AreaEditSave || !mounted) return;
    final area = result.area;
    setState(() {
      _areas.add(area);
      _selectedAreaIds.add(area.id);
    });
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    try {
      // Sem nome o app aceita, mas pede o nome de novo na próxima abertura
      // (UserProfile.load() devolve null).
      final name = _nameController.text.trim();
      if (name.isNotEmpty) {
        await UserProfile.save(name: name, photoBytes: _photoBytes);
      }

      final selectedAreas =
          _areas.where((a) => _selectedAreaIds.contains(a.id)).toList();
      final areas =
          selectedAreas.isEmpty ? AreaConfig.defaultAreas() : selectedAreas;
      await AreaConfig.saveAreas(areas);

      final prefs = await SharedPreferences.getInstance();
      final controllers = <String, TaskController>{};
      for (final area in areas) {
        List<TaskGroup>? defaults;
        if (area.id == 'pessoal') {
          defaults = _includeExamples
              ? TaskController.defaultPessoalGroups()
              : [TaskGroup(id: 1, name: 'Tarefas', tasks: const [])];
        } else if (area.id == 'trabalho') {
          defaults = _includeExamples
              ? TaskController.defaultTrabalhoGroups()
              : [TaskGroup(id: 1, name: 'Tarefas', tasks: const [])];
        } else {
          defaults = [TaskGroup(id: 1, name: 'Tarefas', tasks: const [])];
        }
        // Se a área já existia salva no aparelho (ex.: reinstalação sem
        // limpar dados), carrega o estado real em vez de sobrescrever.
        final loaded = await TaskController.load(
          storageKey: area.storageKey,
          defaultGroups: defaults,
        );
        // Primeira vez desta área (nada salvo no aparelho): a pasta inicial
        // é "Tarefas" e o estado inicial (exemplos ou vazio) é gravado já
        // aqui, em vez de ficar para a primeira alteração.
        final saved = prefs.getString(area.storageKey);
        if (saved == null || saved.isEmpty) {
          if (area.id != 'pessoal' &&
              area.id != 'trabalho' &&
              loaded.groups.length == 1) {
            loaded.renameGroup(loaded.groups.first, 'Tarefas');
          }
          await loaded.save();
        }
        controllers[area.id] = loaded;
      }

      for (final ctrl in controllers.values) {
        await ctrl.save();
      }
      await OnboardingProgress.markCompleted();
      await OnboardingProgress.clearStep();
      if (!mounted) return;

      // A home recebe o controller da primeira área (Pessoal normalmente) e
      // usa o mapa `initialControllers` para as demais. Se a primeira não for
      // "pessoal", o slot de Pessoal precisa do controller dele à parte.
      final homeController = controllers[areas.first.id]!;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(
          builder: (_) => HomeScreen(
            userName: name,
            photoBytes: _photoBytes,
            controller: homeController,
            trabalhoController: controllers['trabalho'],
            initialAreas: areas,
            initialControllers: controllers,
            showSwipeHint: true,
          ),
        ),
        (route) => false,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _finishing = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Não foi possível salvar. Tente novamente.')),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  /// Atualiza a página quando o botão é pressionado e devolve a interface.
  /// Sincroniza o passo com o que está visível no PageView (ex.: arrasto
  /// horizontal entre os passos). O [_page] continua sendo a fonte da verdade
  /// para os botões; aqui só evitamos que a barra de progresso e o botão fiquem
  /// defasados em relação à página mostrada.
  void _onPageSettled(int page) {
    if (!mounted || _page == page) return;
    if (_finishing) return;
    setState(() {
      _page = page;
      _stepDone = _isStepSatisfied(page);
    });
    _saveProgress(page);
  }

  Widget _pad(BuildContext context, Widget child) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ));

    return Container(
      decoration: const BoxDecoration(gradient: kPrimaryGradientColor),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Brilho decorativo suave, igual ao da home.
            Positioned(
              top: -120,
              right: -90,
              child: _Glow(size: 300),
            ),
            Positioned(
              bottom: -60,
              left: -130,
              child: _Glow(size: 320),
            ),
            SafeArea(
              child: Column(
                children: [
                  _buildTopBar(),
                  Expanded(
                    child: PageView(
                      key: const Key('onboarding-page-view'),
                      controller: _pageController,
                      // O passo atual é controlado por _page (fonte da
                      // verdade); quando o usuário arrasta para trocar de
                      // passo, o callback sincroniza o estado.
                      onPageChanged: _onPageSettled,
                      children: [
                        _buildWelcome(context),
                        _buildProfile(context),
                        _buildAreas(context),
                        _buildExamples(context),
                      ],
                    ),
                  ),
                  _buildBottomArea(),
                ],
              ),
            ),
            if (_finishing)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.white.withValues(alpha: 0.35),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    // Sempre dá para pular o que falta (no último passo, "Pular" conclui).
    final canSkip = _page >= OnboardingStepIndex.profile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: Row(
        children: [
          IconButton(
            key: const Key('onboarding-back'),
            onPressed: _canGoBack ? _onBack : null,
            tooltip: 'Voltar',
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: _canGoBack ? Colors.white : Colors.transparent,
            ),
          ),
          Expanded(child: _StepBar(current: _page, total: _pageCount)),
          const SizedBox(width: 6),
          SizedBox(
            width: 70,
            height: 40,
            child: canSkip
                ? TextButton(
                    key: const Key('onboarding-skip'),
                    onPressed: _skip,
                    child: Text(
                      'Pular',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomArea() {
    final String label;
    if (_isLastStep) {
      label = 'Começar';
    } else if (_page == OnboardingStepIndex.welcome) {
      label = 'Vamos lá';
    } else {
      label = 'Continuar';
    }

    final bool showPrimary = _canAdvance;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
        child: SizedBox(
          height: 56,
          child: _page == OnboardingStepIndex.welcome
              ? _PrimaryButton(
                  key: const Key('onboarding-primary'),
                  label: label,
                  onPressed: _next,
                )
              : AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: showPrimary ? 1 : 0.55,
                  child: _PrimaryButton(
                    key: const Key('onboarding-primary'),
                    label: label,
                    onPressed: showPrimary ? _next : null,
                  ),
                ),
        ),
      ),
    );
  }

  // ---- Passo 0: boas-vindas ------------------------------------------------

  Widget _buildWelcome(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Em telas baixas a arte encolhe para o texto nunca estourar.
          final compact = constraints.maxHeight < 620;
          final children = <Widget>[
            const SizedBox(height: 8),
            Center(
              child: _WelcomeMark(size: compact ? 120 : 168),
            ),
            const SizedBox(height: 18),
            Text(
              'Suas tarefas,\ndo seu jeito.',
              key: const Key('onboarding-welcome-title'),
              style: GoogleFonts.poppins(
                fontSize: 34,
                height: 1.12,
                color: Colors.white,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Organize o pessoal e o trabalho em um só lugar. '
              'Um passo de cada vez, sem complicação.',
              style: GoogleFonts.poppins(
                fontSize: 15.5,
                height: 1.5,
                color: Colors.white.withValues(alpha: 0.92),
              ),
            ),
            const SizedBox(height: 26),
            const _WelcomePills(),
            const SizedBox(height: 8),
          ];

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
            child: ConstrainedBox(
              constraints:
                  BoxConstraints(minHeight: constraints.maxHeight - 26),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisAlignment: MainAxisAlignment.center,
                children: children,
              ),
            ),
          );
        },
      ),
    );
  }

  // ---- Passo 1: perfil -----------------------------------------------------

  Widget _buildProfile(BuildContext context) {
    return _pad(
      context,
      SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepTag(label: 'Só pra te chamar direito'),
            const SizedBox(height: 10),
            _StepTitle('Como podemos te chamar?'),
            const SizedBox(height: 8),
            _StepSubtitle(
              'O nome aparece na saudação da tela principal. '
              'Toque na foto para escolher uma — é opcional.',
            ),
            const SizedBox(height: 18),
            Center(
                child: _PulseHint(animate: _pulsePhoto, child: _buildAvatar())),
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: _pickingPhoto ? null : _pickPhoto,
                child: Container(
                  key: const Key('onboarding-photo-hint'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.10),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _photoBytes == null
                            ? Icons.add_a_photo_outlined
                            : Icons.cameraswitch_rounded,
                        size: 16,
                        color: kSecondaryColor,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _photoBytes == null
                              ? 'Toque para escolher uma foto'
                              : 'Toque para trocar a foto',
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            color: kSecondaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: TextField(
                key: const Key('name-field'),
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _next(),
                style: GoogleFonts.poppins(color: Colors.black87),
                decoration: InputDecoration(
                  labelText: 'Seu nome',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  labelStyle: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600,
                  ),
                  hintText: 'Toque e digite seu nome',
                  hintStyle: GoogleFonts.poppins(
                    color: Colors.black38,
                    fontSize: 15,
                  ),
                  prefixIcon: const Icon(
                    Icons.person_outline_rounded,
                    color: kSecondaryColor,
                  ),
                  filled: true,
                  fillColor: const Color(0xFFFAF7F0),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Fica só aqui no aparelho. Nada é enviado para servidores.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return GestureDetector(
      key: const Key('onboarding-avatar'),
      onTap: _pickingPhoto ? null : _pickPhoto,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.22),
              border: Border.all(color: Colors.white, width: 3),
              image: _photoBytes == null
                  ? null
                  : DecorationImage(
                      image: MemoryImage(_photoBytes!),
                      fit: BoxFit.cover,
                    ),
            ),
            child: _photoBytes == null
                ? Icon(
                    _pickingPhoto
                        ? Icons.hourglass_top_rounded
                        : Icons.add_a_photo_outlined,
                    color: Colors.white,
                    size: 34,
                  )
                : null,
          ),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: const Icon(
              Icons.edit_rounded,
              size: 16,
              color: kSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }

  // ---- Passo 2: áreas ------------------------------------------------------

  Widget _buildAreas(BuildContext context) {
    // Tudo numa única rolagem (em telas baixas o passo não cabe de uma vez).
    return _pad(
      context,
      SingleChildScrollView(
        key: const Key('onboarding-areas-list'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepTag(label: 'Suas áreas'),
            const SizedBox(height: 10),
            _StepTitle('Separe cada parte da sua vida'),
            const SizedBox(height: 8),
            _StepSubtitle(
              'Escolha as áreas que quer começar. Dá para criar novas depois, '
              'com nome, ícone e cores próprios.',
            ),
            const SizedBox(height: 20),
            for (final area in _areas)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _AreaOptionCard(
                  key: Key('onboarding-area-${area.id}'),
                  area: area,
                  selected: _selectedAreaIds.contains(area.id),
                  onTap: () => _toggleArea(area),
                ),
              ),
            _AddAreaCard(onTap: _addCustomArea),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ---- Passo 3: tarefas de exemplo ----------------------------------------

  Widget _buildExamples(BuildContext context) {
    return _pad(
      context,
      SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StepTag(label: 'Tarefas de exemplo'),
            const SizedBox(height: 10),
            _StepTitle('Comece com tarefas de exemplo?'),
            const SizedBox(height: 8),
            _StepSubtitle(
              'Elas mostram como as pastas funcionam — dá para concluir, '
              'editar ou excluir quando quiser.',
            ),
            const SizedBox(height: 20),
            _ChoiceCard(
              key: const Key('onboarding-examples-yes'),
              selected: _includeExamples,
              title: 'Sim, com exemplos',
              subtitle:
                  'Pessoal e Trabalho já vêm com algumas tarefas para testar.',
              icon: Icons.auto_awesome_rounded,
              onTap: () => setState(() => _includeExamples = true),
            ),
            const SizedBox(height: 10),
            _ChoiceCard(
              key: const Key('onboarding-examples-no'),
              selected: !_includeExamples,
              title: 'Não, começar do zero',
              subtitle: 'As áreas ficam criadas, mas sem nenhuma tarefa.',
              icon: Icons.cleaning_services_rounded,
              onTap: () => setState(() => _includeExamples = false),
            ),
            const SizedBox(height: 16),
            _InfoNote(
              icon: Icons.touch_app_rounded,
              text: 'Toque em uma tarefa para abrir a tela cheia, '
                  'e deslize para cima no card para abrir a pasta atual.',
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Widgets auxiliares (minimalistas, mesma linguagem visual do app)
// -----------------------------------------------------------------------------

/// Marcador visual do passo de boas-vindas: um card em miniatura, como o da
/// tela principal.
/// Destaca levemente um alvo tocável (foto do perfil) com um anel pulsante.
class _PulseHint extends StatefulWidget {
  const _PulseHint({required this.child, this.animate = true});

  final Widget child;
  final bool animate;

  @override
  State<_PulseHint> createState() => _PulseHintState();
}

class _PulseHintState extends State<_PulseHint>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _PulseHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35 + 0.5 * t),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: 0.12 + 0.18 * t),
                blurRadius: 10 + 10 * t,
                spreadRadius: 1 + 3 * t,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

class _WelcomeMark extends StatelessWidget {
  const _WelcomeMark({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final scale = size / 168;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28 * scale),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 168,
          height: 168,
          child: _markContent(),
        ),
      ),
    );
  }

  Widget _markContent() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: kPrimaryGradientColor,
          ),
          child: const Icon(
            Icons.check_rounded,
            color: Colors.white,
            size: 30,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Pessoal',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 26),
          child: Column(
            children: [
              for (final done in const [true, false, false])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? kSecondaryColor : Colors.transparent,
                          border: Border.all(
                            color: done ? kSecondaryColor : Colors.black26,
                            width: 1.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        height: 6,
                        width: done ? 56 : 72,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WelcomePills extends StatelessWidget {
  const _WelcomePills();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.swipe_rounded, 'Áreas lado a lado'),
      (Icons.folder_rounded, 'Pastas e listas'),
      (Icons.backup_outlined, 'Backup .zip'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(item.$1, size: 16, color: Colors.white),
                const SizedBox(width: 6),
                Text(
                  item.$2,
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StepBar extends StatelessWidget {
  const _StepBar({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < total; i++)
          Expanded(
            child: AnimatedContainer(
              key: Key('onboarding-progress-$i'),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOut,
              height: 6,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i <= current
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.32),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}

class _StepTag extends StatelessWidget {
  const _StepTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Text(
          label.toUpperCase(),
          style: GoogleFonts.poppins(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StepTitle extends StatelessWidget {
  const _StepTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 27,
        height: 1.15,
        color: Colors.white,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
    );
  }
}

class _StepSubtitle extends StatelessWidget {
  const _StepSubtitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.poppins(
        fontSize: 14.5,
        height: 1.45,
        color: Colors.white.withValues(alpha: 0.92),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(18),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: kSecondaryColor,
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_rounded,
              color: kSecondaryColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaOptionCard extends StatelessWidget {
  const _AreaOptionCard({
    super.key,
    required this.area,
    required this.selected,
    required this.onTap,
  });

  final AreaConfig area;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.5),
          width: 1.5,
        ),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.10),
                  blurRadius: 16,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: area.gradient,
                  ),
                  child: Icon(area.icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        area.name,
                        style: GoogleFonts.poppins(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.black87 : Colors.white,
                        ),
                      ),
                      Text(
                        area.id == 'pessoal'
                            ? 'Sua vida, metas e hábitos'
                            : area.id == 'trabalho'
                                ? 'Projetos, prazos e reuniões'
                                : 'Área personalizada',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: selected
                              ? Colors.black45
                              : Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? kSecondaryColor : Colors.white,
                  size: 26,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddAreaCard extends StatelessWidget {
  const _AddAreaCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('onboarding-add-area'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.55),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white.withValues(alpha: 0.2),
                ),
                child: const Icon(
                  Icons.create_new_folder_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Criar outra área',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              const Icon(Icons.add_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final bool selected;
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? Colors.white : Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.5),
          width: 1.5,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: selected ? kSecondaryColor : Colors.white,
                  size: 26,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.black87 : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          height: 1.35,
                          color: selected
                              ? Colors.black45
                              : Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: selected ? kSecondaryColor : Colors.white,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.white.withValues(alpha: 0.9)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.4,
              color: Colors.white.withValues(alpha: 0.9),
            ),
          ),
        ),
      ],
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size});

  final double size;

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
              Colors.white.withValues(alpha: 0.22),
              Colors.white.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Índices dos passos do onboarding.
abstract class OnboardingStepIndex {
  static const welcome = 0;
  static const profile = 1;
  static const areas = 2;
  static const examples = 3;
  static const total = 4;
}
