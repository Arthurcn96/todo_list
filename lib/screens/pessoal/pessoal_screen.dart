import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/task.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/screens/principal/components/pessoal_card.dart';
import 'package:todo_list/widgets/blurred_text.dart';
import 'package:todo_list/widgets/task_check_circle.dart';
import 'package:todo_list/widgets/tasks_menu_button.dart';

/// Abre a tela de "Pessoal" ou "Trabalho" expandindo o card a partir do [fromRect] dele.
Route<void> pessoalRoute(
  TaskController controller,
  Rect fromRect, {
  CategoryConfig config = CategoryConfig.pessoal,
  GlobalKey? menuKey,
}) {
  return PageRouteBuilder<void>(
    // Transparente: ao puxar a tela para baixo, a home aparece atrás do quadro.
    opaque: false,
    transitionDuration: const Duration(milliseconds: 520),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (context, animation, secondaryAnimation) {
      return PessoalScreen(
        controller: controller,
        config: config,
        fromRect: fromRect,
        routeAnimation: animation,
        menuKey: menuKey,
      );
    },
    // O quadro branco e a revelação do conteúdo são desenhados pela própria
    // tela, para que o fundo acompanhe a puxada para baixo.
    transitionsBuilder: (context, animation, secondaryAnimation, child) =>
        child,
  );
}

/// Física do carrossel de pastas que congela a página durante um gesto vertical.
///
/// Sem isso, um arrasto diagonal movia a página e a puxada ao mesmo tempo.
/// Usada com `pageSnapping: false` para ficar por fora do PageScrollPhysics.
class _PullAwarePageScrollPhysics extends PageScrollPhysics {
  const _PullAwarePageScrollPhysics({
    required this.isLocked,
    super.parent,
  });

  /// Lida a cada evento: o gesto pode começar antes de ser classificado.
  final bool Function() isLocked;

  @override
  _PullAwarePageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _PullAwarePageScrollPhysics(
      isLocked: isLocked,
      parent: buildParent(ancestor),
    );
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    if (isLocked()) return 0;
    return super.applyPhysicsToUserOffset(position, offset);
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    // Sem inércia também: soltar na diagonal não pode "voar" para outra pasta.
    if (isLocked()) return null;
    return super.createBallisticSimulation(position, velocity);
  }
}

class PessoalScreen extends StatefulWidget {
  const PessoalScreen({
    super.key,
    required this.controller,
    this.config = CategoryConfig.pessoal,
    this.fromRect,
    this.routeAnimation,
    this.menuKey,
  });

  final TaskController controller;
  final CategoryConfig config;

  /// Chave para a dica guiada localizar o botão de três pontinhos da tela cheia.
  final GlobalKey? menuKey;

  /// Retângulo do card de origem, de onde o quadro branco cresce.
  final Rect? fromRect;

  /// Animação de entrada/saída da rota. Quando nula, a tela já está aberta.
  final Animation<double>? routeAnimation;

  @override
  State<PessoalScreen> createState() => _PessoalScreenState();
}

class _PessoalScreenState extends State<PessoalScreen>
    with SingleTickerProviderStateMixin {
  /// Distância (px) que a tela precisa ser puxada para baixo para fechar.
  static const double _dismissDistance = 96;

  /// Limite elástico da puxada.
  static const double _maxPull = 280;

  /// Velocidade (px/s) que fecha mesmo com uma puxada curta.
  static const double _dismissVelocity = 700;

  late final PageController _pageController;
  late int _lastIndex;
  bool _isClosing = false;

  /// Quanto o conteúdo já desceu junto com o dedo, em pixels.
  final ValueNotifier<double> _pull = ValueNotifier<double>(0);
  late final AnimationController _settle;
  Animation<double>? _settleAnimation;
  VoidCallback? _settleListener;

  /// Um ScrollController por pasta: assim o gesto sabe se a lista já está no topo.
  final Map<int, ScrollController> _scrollControllers = {};

  /// Ponteiros que começaram o toque em cima da lista de tarefas.
  final Set<int> _pointersOnList = <int>{};

  Offset? _pointerStart;
  Axis? _pointerAxis;
  bool _startedOnList = false;
  bool _pulling = false;
  double _pullBase = 0;
  double _pullStartY = 0;
  bool _reordering = false;
  VelocityTracker? _velocityTracker;

  /// Enquanto o gesto atual é vertical, o PageView das pastas não pode andar:
  /// um arrasto diagonal ou fecha a tela, ou troca de pasta, nunca os dois.
  bool _pageSwipeLocked = false;
  late final _PullAwarePageScrollPhysics _pagePhysics =
      _PullAwarePageScrollPhysics(isLocked: () => _pageSwipeLocked);

  TaskController get _controller => widget.controller;
  CategoryConfig get _config => widget.config;

  ScrollController _scrollControllerFor(TaskGroup group) =>
      _scrollControllers.putIfAbsent(group.id, ScrollController.new);

  /// A lista da pasta atual está no topo? Sem lista, conta como topo.
  bool get _activeListAtTop {
    final controller = _scrollControllers[_controller.selected.id];
    if (controller == null || !controller.hasClients) return true;
    return controller.position.pixels <= 0.5;
  }

  void safePop() {
    if (_isClosing || !mounted) return;
    _isClosing = true;
    _controller.sortCompletedToEnd();
    Navigator.of(context).maybePop();
  }

  @override
  void initState() {
    super.initState();

    _lastIndex = _controller.selectedIndex;
    _pageController = PageController(
      initialPage: loopInitialPage(
        _controller.groups.length,
        _lastIndex,
      ),
    );
    _settle = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _controller.addListener(_syncPage);
  }

  @override
  void dispose() {
    _controller.removeListener(_syncPage);
    _pageController.dispose();
    _settle.dispose();
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    _scrollControllers.clear();
    _pull.dispose();
    super.dispose();
  }

  // --- Puxar para baixo para fechar -----------------------------------------

  /// Anima a puxada de volta para [target] (normalmente 0) quando o gesto solta.
  void _settlePullTo(double target) {
    final previousAnimation = _settleAnimation;
    final previousListener = _settleListener;
    if (previousAnimation != null && previousListener != null) {
      previousAnimation.removeListener(previousListener);
    }

    final animation = Tween<double>(begin: _pull.value, end: target).animate(
      CurvedAnimation(parent: _settle, curve: Curves.easeOutCubic),
    );
    void listener() => _pull.value = animation.value;

    _settleAnimation = animation;
    _settleListener = listener;
    animation.addListener(listener);
    _settle.forward(from: 0);
  }

  /// Fecha com a animação de encolhimento padrão: o quadro volta a terminar
  /// exatamente no card, então o título (Hero) pousa sobre ele.
  void _dismissPulling() {
    safePop();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (_reordering) return;
    _pointerStart = event.position;
    _pointerAxis = null;
    _pageSwipeLocked = false;
    _pulling = false;
    _startedOnList = _pointersOnList.contains(event.pointer);
    _velocityTracker = VelocityTracker.withKind(event.kind)
      ..addPosition(event.timeStamp, event.position);
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final start = _pointerStart;
    if (start == null || _reordering) return;

    _velocityTracker?.addPosition(event.timeStamp, event.position);

    final delta = event.position - start;
    if (_pointerAxis == null) {
      if (delta.distance < kTouchSlop) return;
      // Trava a direção: deslizes horizontais continuam trocando de pasta.
      _pointerAxis = delta.dx.abs() > delta.dy.abs() * 1.15
          ? Axis.horizontal
          : Axis.vertical;
      // Trava a página no mesmo frame em que o gesto é classificado: o
      // Listener roda antes dos reconhecedores de gesto.
      _pageSwipeLocked = _pointerAxis == Axis.vertical;
    }
    if (_pointerAxis != Axis.vertical) return;

    // Se o gesto começou na lista e ela não está no topo, ela rola primeiro.
    if (_startedOnList && !_activeListAtTop) {
      if (_pulling || _pull.value != 0) {
        _pulling = false;
        _pull.value = 0;
      }
      return;
    }

    if (!_pulling) {
      _pulling = true;
      _settle.stop();
      _pullBase = _pull.value;
      _pullStartY = event.position.dy;
    }

    final next =
        (_pullBase + event.position.dy - _pullStartY).clamp(0.0, _maxPull);
    if (next != _pull.value) _pull.value = next;
  }

  void _endPull(PointerEvent event) {
    _pointerStart = null;
    _pointerAxis = null;
    final wasPulling = _pulling;
    _pulling = false;
    if (!wasPulling) return;

    _velocityTracker?.addPosition(event.timeStamp, event.position);
    final dy = _velocityTracker?.getVelocityEstimate()?.pixelsPerSecond.dy ?? 0;

    if (_pull.value >= _dismissDistance ||
        (_pull.value > 32 && dy > _dismissVelocity)) {
      _dismissPulling();
      return;
    }

    if (_pull.value > 0) _settlePullTo(0);
  }

  void _handlePointerUp(PointerUpEvent event) => _endPull(event);

  void _handlePointerCancel(PointerCancelEvent event) => _endPull(event);

  void _handleListPointerDown(PointerDownEvent event) {
    _pointersOnList.add(event.pointer);
  }

  void _handleListPointerUp(PointerEvent event) {
    _pointersOnList.remove(event.pointer);
  }

  /// Quando uma pasta nova é criada pelo menu, desliza até ela pelo caminho mais curto.
  void _syncPage() {
    final target = _controller.selectedIndex;
    if (target == _lastIndex) return;

    _lastIndex = target;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      final groupsCount = _controller.groups.length;
      if (groupsCount == 0) return;

      final currentPage = _pageController.page?.round() ?? 0;
      final currentActual = groupsCount > 1
          ? (currentPage % groupsCount + groupsCount) % groupsCount
          : currentPage;
      if (currentActual == target) return;

      final diff = shortestStep(currentActual, target, groupsCount);
      final destination = currentPage + diff;

      _pageController.animateToPage(
        destination,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _handlePageChanged(int index) {
    final length = _controller.groups.length;
    final realIndex = length > 1 ? (index % length + length) % length : index;
    _lastIndex = realIndex;
    _controller.select(realIndex);
  }

  Future<void> _openTaskDialog({Task? task}) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar',
      barrierColor: Colors.black.withValues(alpha: 0.35),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, __) {
        return _TaskEditorDialog(
          controller: _controller,
          group: _controller.selected,
          task: task,
          config: _config,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curve = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curve,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.92, end: 1.0).animate(curve),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final animation =
        widget.routeAnimation ?? const AlwaysStoppedAnimation<double>(1);
    final content = PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _controller.sortCompletedToEnd();
        }
      },
      child: Listener(
        // Opaco: a rota é transparente e a puxada precisa receber todos os toques.
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handlePointerDown,
        onPointerMove: _handlePointerMove,
        onPointerUp: _handlePointerUp,
        onPointerCancel: _handlePointerCancel,
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _controller,
              builder: (context, _) {
                final groups = _controller.groups;
                final selected = _controller.selected;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 8, 0),
                      child: Row(
                        children: [
                          IconButton(
                            key: const Key('pessoal-close'),
                            tooltip: 'Fechar',
                            onPressed: safePop,
                            color: Colors.black54,
                            icon: const Icon(Icons.close_rounded),
                          ),
                          // A área livre do topo também faz parte do gesto de
                          // puxar para baixo (tratado no Listener da tela).
                          Expanded(
                            child: Row(
                              children: [
                                const Spacer(),
                                Text(
                                  "${_controller.doneOf(selected)} de ${_controller.totalOf(selected)}",
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors.black45,
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                            ),
                          ),
                          TasksMenuButton(
                            key: widget.menuKey,
                            controller: _controller,
                            color: Colors.black54,
                            showHiddenOption: false,
                            showHideCompletedOption: true,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: PageView.builder(
                        key: const Key('groups-page-view'),
                        controller: _pageController,
                        // A física cuida do snap; o lock vertical impede que a
                        // página ande junto com a puxada para fechar.
                        pageSnapping: false,
                        physics: _pagePhysics,
                        itemCount: groups.length > 1 ? null : groups.length,
                        onPageChanged: _handlePageChanged,
                        itemBuilder: (context, index) {
                          final group = groups.length > 1
                              ? groups[index % groups.length]
                              : groups[index];
                          return _GroupPage(
                            controller: _controller,
                            group: group,
                            config: _config,
                            scrollController: _scrollControllerFor(group),
                            onListPointerDown: _handleListPointerDown,
                            onListPointerUp: _handleListPointerUp,
                            onReorderStart: () => _reordering = true,
                            onReorderEnd: () => _reordering = false,
                            onEditTask: (task) => _openTaskDialog(task: task),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          floatingActionButton: Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: _config.gradient,
                boxShadow: [
                  BoxShadow(
                    color: _config.secondaryColor.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('add-task-button'),
                  onTap: () => _openTaskDialog(),
                  child: const SizedBox(
                    width: 58,
                    height: 58,
                    child: Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      child: content,
      builder: (context, child) {
        final t = animation.value;
        // O branco cresce do card e chega à tela inteira antes do título.
        final expansion = Curves.easeInOutCubic
            .transform(const Interval(0, 0.55).transform(t));
        // O conteúdo só aparece depois que o fundo branco já tomou a tela.
        final contentBase = const Interval(0.6, 0.95).transform(t);
        final contentOpacity = animation.status == AnimationStatus.reverse
            ? Curves.easeInCubic.transform(contentBase)
            : Curves.easeOutCubic.transform(contentBase);

        final fullScreen = Offset.zero & MediaQuery.sizeOf(context);

        return Stack(
          children: [
            // Quadro branco que sai do card, cobre a tela e acompanha a puxada.
            ValueListenableBuilder<double>(
              valueListenable: _pull,
              builder: (context, pull, _) {
                // A puxada entra como origem do encolhimento: assim o quadro
                // volta a terminar exatamente no card, mesmo depois de arrastado.
                final lift = (pull / _maxPull).clamp(0.0, 1.0) * expansion;
                return Positioned.fromRect(
                  rect: Rect.lerp(
                    widget.fromRect ?? fullScreen,
                    fullScreen.shift(Offset(0, pull)),
                    expansion,
                  )!,
                  child: DecoratedBox(
                    key: const Key('pessoal-sheet'),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(
                        16 * (1 - expansion) + 24 * lift,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: 0.14 * (1 - expansion) + 0.18 * lift,
                          ),
                          blurRadius: 24 * (1 - expansion) + 28 * lift,
                          offset: Offset(
                            0,
                            10 * (1 - expansion) + 12 * lift,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            Positioned.fill(
              child: Opacity(
                opacity: contentOpacity.clamp(0.0, 1.0),
                child: ValueListenableBuilder<double>(
                  valueListenable: _pull,
                  builder: (context, pull, child) => Transform.translate(
                    offset: Offset(0, pull),
                    child: child,
                  ),
                  child: child,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GroupPage extends StatelessWidget {
  const _GroupPage({
    required this.controller,
    required this.group,
    required this.config,
    required this.scrollController,
    required this.onListPointerDown,
    required this.onListPointerUp,
    required this.onReorderStart,
    required this.onReorderEnd,
    required this.onEditTask,
  });

  final TaskController controller;
  final TaskGroup group;
  final CategoryConfig config;
  final ScrollController scrollController;
  final ValueChanged<PointerDownEvent> onListPointerDown;
  final ValueChanged<PointerEvent> onListPointerUp;
  final VoidCallback onReorderStart;
  final VoidCallback onReorderEnd;
  final ValueChanged<Task> onEditTask;

  @override
  Widget build(BuildContext context) {
    final tasks = controller.visibleTasksOf(group);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Cabeçalho com os títulos da categoria e da pasta.
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: categoryMainTitleHeroTag(config.heroPrefix, group.id),
                createRectTween: pessoalTitleRectTween,
                flightShuttleBuilder: (
                  flightContext,
                  animation,
                  direction,
                  fromHeroContext,
                  toHeroContext,
                ) {
                  return categoryMainTitleShuttle(
                    flightContext,
                    animation,
                    direction,
                    fromHeroContext,
                    toHeroContext,
                    config.name,
                  );
                },
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    config.name,
                    style: GoogleFonts.poppins(
                      fontSize: 34,
                      height: 1.1,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // O subtítulo da pasta (ex.: Tarefas, Filmes) que voou do card até aqui
              Hero(
                tag: categorySubtitleHeroTag(config.heroPrefix, group.id),
                createRectTween: pessoalTitleRectTween,
                flightShuttleBuilder: (
                  flightContext,
                  animation,
                  direction,
                  fromHeroContext,
                  toHeroContext,
                ) {
                  return pessoalTitleShuttle(
                    flightContext,
                    animation,
                    direction,
                    fromHeroContext,
                    toHeroContext,
                    group.name,
                  );
                },
                child: Material(
                  type: MaterialType.transparency,
                  child: Text(
                    group.name,
                    key: Key('${config.heroPrefix}-subtitle-${group.id}'),
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.black45,
                      fontWeight: FontWeight.w500,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Expanded(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: onListPointerDown,
            onPointerUp: onListPointerUp,
            onPointerCancel: onListPointerUp,
            child: tasks.isEmpty
                ? Center(
                    child: Text(
                      group.tasks.isEmpty
                          ? 'Nenhuma tarefa por aqui.\nUse o + para começar.'
                          : 'Nada pendente por aqui.\n'
                              'As concluídas estão escondidas.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        height: 1.5,
                        color: Colors.black38,
                      ),
                    ),
                  )
                : ScrollConfiguration(
                    // O brilho de overscroll brigaria com o gesto de fechar.
                    behavior: ScrollConfiguration.of(context)
                        .copyWith(overscroll: false),
                    child: ReorderableListView.builder(
                      scrollController: scrollController,
                      buildDefaultDragHandles: false,
                      physics: const ClampingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
                      itemCount: tasks.length,
                      onReorderStart: (_) => onReorderStart(),
                      onReorderEnd: (_) => onReorderEnd(),
                      proxyDecorator: (child, index, animation) {
                        return AnimatedBuilder(
                          animation: animation,
                          builder: (context, _) {
                            return Material(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              elevation: 6 * animation.value,
                              shadowColor: Colors.black26,
                              child: child,
                            );
                          },
                        );
                      },
                      onReorder: (oldIndex, newIndex) {
                        controller.reorderTasks(group, oldIndex, newIndex);
                      },
                      itemBuilder: (context, index) {
                        final task = tasks[index];

                        return _DetailTaskRow(
                          key: ValueKey(task.id),
                          index: index,
                          task: task,
                          blurred: false,
                          activeColor: config.secondaryColor,
                          onToggle: () => controller.toggle(group, task),
                          onEdit: () => onEditTask(task),
                        );
                      },
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

class _DetailTaskRow extends StatelessWidget {
  const _DetailTaskRow({
    super.key,
    required this.index,
    required this.task,
    required this.blurred,
    required this.activeColor,
    required this.onToggle,
    required this.onEdit,
  });

  final int index;
  final Task task;
  final bool blurred;
  final Color activeColor;
  final VoidCallback onToggle;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Color(0xFFF4EFE6),
            width: 1,
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            // Clicar no círculo marca como finalizado
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: TaskCheckCircle(
                  done: task.done,
                  size: 24,
                  color: activeColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Clicar no texto abre o diálogo para editar ou excluir
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onEdit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: GoogleFonts.poppins(
                      fontSize: 15.5,
                      color: task.done ? Colors.black38 : Colors.black87,
                      decoration: task.done
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                    child: BlurredText(
                      text: task.title,
                      blurred: blurred,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            // Alça de arrastar imediata: tocar e arrastar move a tarefa na hora.
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  color: Colors.black26,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskEditorDialog extends StatefulWidget {
  const _TaskEditorDialog({
    required this.controller,
    required this.group,
    this.task,
    this.config = CategoryConfig.pessoal,
  });

  final TaskController controller;
  final TaskGroup group;
  final Task? task;
  final CategoryConfig config;

  @override
  State<_TaskEditorDialog> createState() => _TaskEditorDialogState();
}

class _TaskEditorDialogState extends State<_TaskEditorDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.task?.title ?? '',
  );

  bool get _isEditing => widget.task != null;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _text.text.trim();
    if (title.isEmpty) return;

    if (_isEditing) {
      widget.controller.updateTask(widget.group, widget.task!, title);
    } else {
      widget.controller.addTask(widget.group, title);
    }
    Navigator.of(context).pop();
  }

  void _delete() {
    if (widget.task != null) {
      widget.controller.deleteTask(widget.group, widget.task!);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing ? "Editar tarefa" : "Nova tarefa",
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Fechar',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  icon: const Icon(Icons.close_rounded, color: Colors.black38),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              "em ${widget.config.name}",
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.black45,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              key: const Key('task-field'),
              controller: _text,
              autofocus: true,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              style: GoogleFonts.poppins(
                color: Colors.black87,
                fontSize: 15,
                height: 1.4,
              ),
              decoration: InputDecoration(
                hintText: 'O que precisa ser feito?',
                hintStyle: GoogleFonts.poppins(
                  color: Colors.black38,
                  fontSize: 15,
                ),
                alignLabelWithHint: true,
                filled: true,
                fillColor: const Color(0xFFFAF7F0),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                if (_isEditing) ...[
                  // Botão de excluir compacto à esquerda (apenas o ícone)
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFECEF),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: IconButton(
                      key: const Key('delete-task-button'),
                      tooltip: 'Excluir tarefa',
                      onPressed: _delete,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: widget.config.secondaryColor,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                // Botão principal ocupando o resto do espaço
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: widget.config.gradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ElevatedButton(
                      key: const Key('add-task-confirm'),
                      onPressed: _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shadowColor: Colors.transparent,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        _isEditing ? "Salvar" : "Adicionar",
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
