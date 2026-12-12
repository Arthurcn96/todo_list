import 'package:flutter/material.dart';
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
}) {
  return PageRouteBuilder<void>(
    transitionDuration: const Duration(milliseconds: 520),
    reverseTransitionDuration: const Duration(milliseconds: 420),
    pageBuilder: (context, animation, secondaryAnimation) {
      return PessoalScreen(controller: controller, config: config);
    },
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      // O branco cresce do card e chega à tela inteira antes do título.
      final expansion = CurvedAnimation(
        parent: animation,
        curve: const Interval(0, 0.55, curve: Curves.easeInOutCubic),
        reverseCurve: const Interval(0, 0.55, curve: Curves.easeInOutCubic),
      );
      // O conteúdo só aparece depois que o fundo branco já tomou a tela.
      final content = CurvedAnimation(
        parent: animation,
        curve: const Interval(0.6, 0.95, curve: Curves.easeOutCubic),
        reverseCurve: const Interval(0.6, 0.95, curve: Curves.easeInCubic),
      );

      return AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final progress = expansion.value;
          final fullScreen = Offset.zero & MediaQuery.sizeOf(context);
          final rect = Rect.lerp(fromRect, fullScreen, progress)!;

          return Stack(
            children: [
              // Fundo branco crescendo do card até a tela inteira.
              Positioned.fromRect(
                rect: rect,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16 * (1 - progress)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: 0.14 * (1 - progress),
                        ),
                        blurRadius: 24 * (1 - progress),
                        offset: Offset(0, 10 * (1 - progress)),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: Opacity(
                  opacity: content.value,
                  child: child,
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

class PessoalScreen extends StatefulWidget {
  const PessoalScreen({
    super.key,
    required this.controller,
    this.config = CategoryConfig.pessoal,
  });

  final TaskController controller;
  final CategoryConfig config;

  @override
  State<PessoalScreen> createState() => _PessoalScreenState();
}

class _PessoalScreenState extends State<PessoalScreen> {
  late final PageController _pageController;
  late int _lastIndex;
  bool _isClosing = false;

  TaskController get _controller => widget.controller;
  CategoryConfig get _config => widget.config;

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
    _controller.addListener(_syncPage);
  }

  @override
  void dispose() {
    _controller.removeListener(_syncPage);
    _pageController.dispose();
    super.dispose();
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
    final realIndex = length > 1
        ? (index % length + length) % length
        : index;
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
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          _controller.sortCompletedToEnd();
        }
      },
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
                        // Toda a área livre do topo também fecha ao puxar para baixo
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.translucent,
                            onVerticalDragEnd: (details) {
                              if (details.primaryVelocity != null &&
                                  details.primaryVelocity! > 200) {
                                safePop();
                              }
                            },
                            onVerticalDragUpdate: (details) {
                              if (details.primaryDelta != null &&
                                  details.primaryDelta! > 12) {
                                safePop();
                              }
                            },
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
                        ),
                        TasksMenuButton(
                          controller: _controller,
                          color: Colors.black54,
                          showHiddenOption: false,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      key: const Key('groups-page-view'),
                      controller: _pageController,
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
    );
  }
}

class _GroupPage extends StatelessWidget {
  const _GroupPage({
    required this.controller,
    required this.group,
    required this.config,
  });

  final TaskController controller;
  final TaskGroup group;
  final CategoryConfig config;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Área do cabeçalho que escuta o gesto de puxar para baixo para fechar
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragEnd: (details) {
            if (details.primaryVelocity != null && details.primaryVelocity! > 200) {
              final state = context.findAncestorStateOfType<_PessoalScreenState>();
              state?.safePop();
            }
          },
          onVerticalDragUpdate: (details) {
            if (details.primaryDelta != null && details.primaryDelta! > 12) {
              final state = context.findAncestorStateOfType<_PessoalScreenState>();
              state?.safePop();
            }
          },
          child: Padding(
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
        ),
        const SizedBox(height: 22),
        Expanded(
          child: group.tasks.isEmpty
              ? GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragEnd: (details) {
                    if (details.primaryVelocity != null &&
                        details.primaryVelocity! > 200) {
                      final state =
                          context.findAncestorStateOfType<_PessoalScreenState>();
                      state?.safePop();
                    }
                  },
                  onVerticalDragUpdate: (details) {
                    if (details.primaryDelta != null &&
                        details.primaryDelta! > 12) {
                      final state =
                          context.findAncestorStateOfType<_PessoalScreenState>();
                      state?.safePop();
                    }
                  },
                  child: Center(
                    child: Text(
                      'Nenhuma tarefa por aqui.\nUse o + para começar.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        height: 1.5,
                        color: Colors.black38,
                      ),
                    ),
                  ),
                )
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    // Quando a lista já está no topo (pixels <= 0) ou ultrapassa o topo (overscroll negativo):
                    if (notification.metrics.axis == Axis.vertical) {
                      if (notification is OverscrollNotification &&
                          notification.overscroll < 0) {
                        final state =
                            context.findAncestorStateOfType<_PessoalScreenState>();
                        state?.safePop();
                        return true;
                      }
                      if (notification is ScrollUpdateNotification &&
                          notification.metrics.pixels <= 0 &&
                          (notification.scrollDelta ?? 0) < -6) {
                        final state =
                            context.findAncestorStateOfType<_PessoalScreenState>();
                        state?.safePop();
                        return true;
                      }
                    }
                    return false;
                  },
                  child: ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    physics: const ClampingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 120),
                    itemCount: group.tasks.length,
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
                      final task = group.tasks[index];

                      return _DetailTaskRow(
                        key: ValueKey(task.id),
                        index: index,
                        task: task,
                        blurred: false,
                        activeColor: config.secondaryColor,
                        onToggle: () => controller.toggle(group, task),
                        onEdit: () {
                          final state =
                              context.findAncestorStateOfType<_PessoalScreenState>();
                          state?._openTaskDialog(task: task);
                        },
                      );
                    },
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
