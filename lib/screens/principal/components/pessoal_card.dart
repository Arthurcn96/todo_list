import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/task.dart';
import 'package:todo_list/models/task_group.dart';
import 'package:todo_list/widgets/blurred_text.dart';
import 'package:todo_list/widgets/task_check_circle.dart';
import 'package:todo_list/widgets/tasks_menu_button.dart';

/// Tag do [Hero] que leva o nome da pasta (subtítulo) do card até a tela cheia.
String categorySubtitleHeroTag(String heroPrefix, int groupId) =>
    '$heroPrefix-subtitle-$groupId';

/// Tag do [Hero] que leva o título macro ("Pessoal" ou "Trabalho") do card até a tela cheia.
String categoryMainTitleHeroTag(String heroPrefix, int groupId) =>
    '$heroPrefix-main-title-$groupId';

/// Aliases para compatibilidade retroativa.
String pessoalTitleHeroTagFor(int groupId) =>
    categorySubtitleHeroTag('pessoal', groupId);

String pessoalMainTitleHeroTagFor(int groupId) =>
    categoryMainTitleHeroTag('pessoal', groupId);

/// Trajeto em arco do subtítulo e do título, como nos movimentos do Material.
RectTween pessoalTitleRectTween(Rect? begin, Rect? end) {
  return MaterialRectArcTween(begin: begin, end: end);
}

/// Mantém o título macro legível e dimensionado suavemente durante o voo.
Widget categoryMainTitleShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
  String title,
) {
  return Material(
    type: MaterialType.transparency,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 34,
          height: 1.1,
          color: Colors.black87,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
        ),
      ),
    ),
  );
}

Widget pessoalMainTitleShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext, [
  String title = "Pessoal",
]) =>
    categoryMainTitleShuttle(
      flightContext,
      animation,
      direction,
      fromHeroContext,
      toHeroContext,
      title,
    );

/// Mantém o subtítulo legível durante o voo.
Widget pessoalTitleShuttle(
  BuildContext flightContext,
  Animation<double> animation,
  HeroFlightDirection direction,
  BuildContext fromHeroContext,
  BuildContext toHeroContext,
  String title,
) {
  return Material(
    type: MaterialType.transparency,
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 14,
          color: Colors.black45,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.4,
        ),
      ),
    ),
  );
}

/// Calcula uma página inicial alta que seja exatamente congruente a [index] mod [length].
int loopInitialPage(int length, int index) {
  if (length <= 1) return index;
  const int multiplier = 500;
  return (multiplier * length) + (index % length);
}

/// Menor deslocamento no carrossel circular infinito entre [from] e [to].
int shortestStep(int from, int to, int length) {
  if (length <= 1) return 0;
  var diff = (to - from) % length;
  if (diff > length / 2) {
    diff -= length;
  } else if (diff < -length / 2) {
    diff += length;
  }
  return diff;
}

class PessoalCard extends StatefulWidget {
  const PessoalCard({
    super.key,
    required this.controller,
    required this.onOpen,
    this.config = CategoryConfig.pessoal,
    this.onEditArea,
    this.menuKey,
  });

  final TaskController controller;
  final FutureOr<void> Function(Rect cardRect) onOpen;
  final CategoryConfig config;
  final VoidCallback? onEditArea;

  /// Chave para a dica guiada localizar o botão de três pontinhos do card.
  final GlobalKey? menuKey;

  @override
  State<PessoalCard> createState() => _PessoalCardState();
}

class _PessoalCardState extends State<PessoalCard> {
  final GlobalKey _cardKey = GlobalKey();
  late final PageController _pageController;
  late int _lastIndex;
  bool _isOpening = false;

  /// Verdadeiro enquanto a tela cheia está por cima deste card.
  bool _isCovered = false;
  double _verticalDragDistance = 0.0;

  TaskController get _controller => widget.controller;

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
    _controller.addListener(_syncPage);
  }

  @override
  void dispose() {
    _controller.removeListener(_syncPage);
    _pageController.dispose();
    super.dispose();
  }

  /// Desliza o card quando a pasta muda por fora dele (menu, nova pasta, tela cheia...).
  void _syncPage() {
    final target = _controller.selectedIndex;
    if (target == _lastIndex) return;

    _lastIndex = target;
    // Sob a tela cheia o card está escondido: não vale animar o carrossel
    // dele. Ao fechar, _alignPageImmediately o alinha à pasta certa.
    if (_isCovered) return;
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
        duration: const Duration(milliseconds: 300),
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

  Future<void> _handleOpen() async {
    if (_isOpening || !mounted) return;
    final box = _cardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    _isOpening = true;
    try {
      final result = widget.onOpen(box.localToGlobal(Offset.zero) & box.size);
      _isCovered = true;
      if (result is Future) {
        await result;
      }
    } finally {
      _isCovered = false;
      if (mounted) {
        _isOpening = false;
        _alignPageImmediately();
      }
    }
  }

  /// Garante que o card pequeno esteja exatamente sincronizado na pasta atual sem saltos.
  void _alignPageImmediately() {
    if (!mounted || !_pageController.hasClients) return;
    final groupsCount = _controller.groups.length;
    if (groupsCount == 0) return;

    final target = _controller.selectedIndex;
    final currentPage = _pageController.page?.round() ?? 0;
    final currentActual = groupsCount > 1
        ? (currentPage % groupsCount + groupsCount) % groupsCount
        : currentPage;

    if (currentActual != target) {
      final diff = shortestStep(currentActual, target, groupsCount);
      _pageController.jumpToPage(currentPage + diff);
      _lastIndex = target;
    }
  }

  void _previousFolder() {
    if (!_pageController.hasClients) return;
    _pageController.previousPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _nextFolder() {
    if (!_pageController.hasClients) return;
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final groups = _controller.groups;
        final isInfinite = groups.length > 1;

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
                spreadRadius: 0,
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 8,
                offset: const Offset(0, 3),
                spreadRadius: -1,
              ),
            ],
          ),
          child: Material(
            key: _cardKey,
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragStart: (_) {
                _verticalDragDistance = 0.0;
              },
              onVerticalDragUpdate: (details) {
                _verticalDragDistance += details.primaryDelta ?? 0.0;
                // Se arrastou para cima mais de 24 pixels de forma contínua:
                if (_verticalDragDistance < -24) {
                  _handleOpen();
                }
              },
              onVerticalDragEnd: (details) {
                // Puxão rápido para cima com velocidade ou deslocamento acumulado:
                if ((details.primaryVelocity != null &&
                        details.primaryVelocity! < -180) ||
                    _verticalDragDistance < -16) {
                  _handleOpen();
                }
              },
              child: Stack(
                children: [
                  InkWell(
                    key: const Key('pessoal-card'),
                    onTap: _handleOpen,
                    child: PageView.builder(
                      key: const Key('card-page-view'),
                      physics: const NeverScrollableScrollPhysics(),
                      controller: _pageController,
                      itemCount: isInfinite ? null : groups.length,
                      onPageChanged: _handlePageChanged,
                      itemBuilder: (context, index) {
                        final group = isInfinite
                            ? groups[index % groups.length]
                            : groups[index];
                        return _CardGroupPage(
                          controller: _controller,
                          group: group,
                          blurred: _controller.hidden,
                          config: widget.config,
                          onEditArea: widget.onEditArea,
                          menuKey: widget.menuKey,
                        );
                      },
                    ),
                  ),
                  if (isInfinite) ...[
                    Positioned(
                      left: 10,
                      bottom: 15,
                      child: _FolderNavButton(
                        key: const Key('prev-folder-button'),
                        icon: Icons.chevron_left_rounded,
                        color: widget.config.secondaryColor,
                        onTap: _previousFolder,
                        tooltip: 'Pasta anterior',
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 15,
                      child: _FolderNavButton(
                        key: const Key('next-folder-button'),
                        icon: Icons.chevron_right_rounded,
                        color: widget.config.secondaryColor,
                        onTap: _nextFolder,
                        tooltip: 'Próxima pasta',
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CardGroupPage extends StatelessWidget {
  const _CardGroupPage({
    required this.controller,
    required this.group,
    required this.blurred,
    required this.config,
    this.onEditArea,
    this.menuKey,
  });

  final TaskController controller;
  final TaskGroup group;
  final bool blurred;
  final CategoryConfig config;
  final VoidCallback? onEditArea;
  final GlobalKey? menuKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                config.icon,
                color: config.secondaryColor,
                size: 28,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Hero(
                      tag:
                          categoryMainTitleHeroTag(config.heroPrefix, group.id),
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
                            fontSize: 24,
                            height: 1.1,
                            color: Colors.black87,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Hero(
                        tag: categorySubtitleHeroTag(
                            config.heroPrefix, group.id),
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.black45,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TasksMenuButton(
                key: menuKey,
                controller: controller,
                onEditArea: onEditArea,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Expanded(
            child: group.tasks.isEmpty
                ? Center(
                    child: Text(
                      'Nenhuma tarefa por aqui.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Colors.black38,
                      ),
                    ),
                  )
                : () {
                    final pendingTasks =
                        group.tasks.where((task) => !task.done).toList();

                    if (pendingTasks.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              color: config.secondaryColor,
                              size: 32,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tudo concluído por aqui! 🎉',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.separated(
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: pendingTasks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 2),
                      itemBuilder: (context, index) {
                        final task = pendingTasks[index];

                        return _CardTaskRow(
                          task: task,
                          blurred: blurred,
                          activeColor: config.secondaryColor,
                          onToggle: () => controller.toggle(group, task),
                        );
                      },
                    );
                  }(),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: controller.groups.length > 1 ? 26 : 0,
            ),
            child: _AnimatedProgressBar(
              progress: controller.progressOf(group),
              doneCount: controller.doneOf(group),
              totalCount: controller.totalOf(group),
              groupsCount: controller.groups.length,
              selectedIndex: controller.selectedIndex,
              primaryColor: config.primaryColor,
              secondaryColor: config.secondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedProgressBar extends StatelessWidget {
  const _AnimatedProgressBar({
    required this.progress,
    required this.doneCount,
    required this.totalCount,
    required this.groupsCount,
    required this.selectedIndex,
    this.primaryColor = kPrimaryColor,
    this.secondaryColor = kSecondaryColor,
  });

  final double progress;
  final int doneCount;
  final int totalCount;
  final int groupsCount;
  final int selectedIndex;
  final Color primaryColor;
  final Color secondaryColor;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, _) {
        final percent = (animatedProgress * 100).round();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text(
                  "$doneCount de $totalCount",
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.black45,
                  ),
                ),
                const Spacer(),
                if (groupsCount > 1)
                  _PageDots(
                    count: groupsCount,
                    index: selectedIndex,
                    activeColor: secondaryColor,
                  ),
                const Spacer(),
                Text(
                  "$percent%",
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: Colors.black45,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: SizedBox(
                height: 5,
                child: LinearProgressIndicator(
                  value: animatedProgress,
                  backgroundColor: primaryColor.withValues(alpha: 0.25),
                  color: secondaryColor,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({
    required this.count,
    required this.index,
    this.activeColor = kSecondaryColor,
  });

  final int count;
  final int index;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            width: i == index ? 14 : 5,
            height: 5,
            decoration: BoxDecoration(
              color: i == index ? activeColor : Colors.black12,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
      ],
    );
  }
}

class _CardTaskRow extends StatelessWidget {
  const _CardTaskRow({
    required this.task,
    required this.blurred,
    required this.activeColor,
    required this.onToggle,
  });

  final Task task;
  final bool blurred;
  final Color activeColor;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          // Apenas o clique no círculo marca como concluído se não estiver borrado/escondido.
          // Quando as tarefas estão escondidas, o check também fica desfocado e desabilitado.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: blurred ? null : onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: blurred ? 4.5 : 0),
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                builder: (context, sigma, child) {
                  if (sigma <= 0.01) return child!;
                  return ImageFiltered(
                    imageFilter: ImageFilter.blur(
                      sigmaX: sigma,
                      sigmaY: sigma,
                      tileMode: TileMode.decal,
                    ),
                    child: child,
                  );
                },
                child: TaskCheckCircle(
                  done: task.done,
                  size: 18,
                  color: activeColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: BlurredText(
              text: task.title,
              blurred: blurred,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: task.done ? Colors.black38 : Colors.black87,
                decoration: task.done
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FolderNavButton extends StatelessWidget {
  const _FolderNavButton({
    super.key,
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Tooltip(
          message: tooltip,
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.08),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 22,
              color: color.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }
}
