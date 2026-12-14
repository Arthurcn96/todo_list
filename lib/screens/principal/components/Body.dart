import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/screens/pessoal/pessoal_screen.dart';
import 'defaulWelcome.dart';
import 'pessoal_card.dart';

class Body extends StatelessWidget {
  const Body({
    super.key,
    required this.userName,
    this.photoBytes,
    this.onTapAvatar,
    required this.areas,
    required this.controllers,
    required this.categoryPageController,
    required this.activeAreaIndex,
    required this.onAddNewArea,
    required this.onEditArea,
    this.cardKeyBuilder,
    this.detailMenuKeyBuilder,
    this.menuKeyBuilder,
    this.avatarKey,
    this.onFirstAvatarTap,
    this.showSwipeHint = false,
  });

  final String userName;
  final Uint8List? photoBytes;
  final VoidCallback? onTapAvatar;
  final List<AreaConfig> areas;
  final Map<String, TaskController> controllers;
  final PageController categoryPageController;

  /// Índice da área exibida, atualizado só quando passa de meia página.
  final ValueListenable<int> activeAreaIndex;
  final VoidCallback onAddNewArea;
  final void Function(AreaConfig area) onEditArea;

  /// Chave global para a dica guiada localizar o card de cada área.
  final GlobalKey Function(String areaId)? cardKeyBuilder;

  /// Chave global do botão de três pontinhos da tela cheia de cada área.
  final GlobalKey Function(String areaId)? detailMenuKeyBuilder;

  /// Chave global da foto do perfil (dica guiada).
  final GlobalKey? avatarKey;

  /// Primeiro toque na foto: consumido para abrir a dica guiada do perfil.
  final bool Function()? onFirstAvatarTap;

  /// Chave global do botão de três pontinhos do card de cada área.
  final GlobalKey Function(String areaId)? menuKeyBuilder;

  /// Dica leve de arrastar o card para o lado (mostrada uma vez após o
  /// onboarding).
  final bool showSwipeHint;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Cabeçalho de saudação FIXO no topo (nunca desliza horizontalmente!)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              ...controllers.values,
              activeAreaIndex,
            ]),
            builder: (context, _) {
              final activeIndex = activeAreaIndex.value.clamp(0, areas.length);

              int? activePending;
              if (activeIndex < areas.length) {
                final area = areas[activeIndex];
                activePending = controllers[area.id]?.pendingCount;
              }

              return DefaultWelcome(
                userName: userName,
                photoBytes: photoBytes,
                pendingTasks: activePending,
                onTapAvatar: onTapAvatar,
                avatarKey: avatarKey,
                onFirstAvatarTap: onFirstAvatarTap,
              );
            },
          ),
        ),

        // 2. Área inferior com o PageView ocupando de ponta a ponta da tela
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth - 40;
              final maxCardHeight = math.max(240.0, constraints.maxHeight - 40);
              final cardHeight = math.min(
                math.max(cardWidth * 1.3, 320.0),
                math.min(500.0, maxCardHeight),
              );

              return Column(
                children: [
                  Expanded(
                    child: _SwipeSection(
                      showHint: showSwipeHint,
                      child: PageView(
                        key: const Key('home-category-page-view'),
                        controller: categoryPageController,
                        physics: const ClampingScrollPhysics(),
                        // Se o usuário trocar de área durante a dica, ela para.
                        onPageChanged: (_) =>
                            _SwipeSection.of(context)?.cancel(),
                        // Monta o card vizinho antes do arrasto começar: o swipe vira
                        // só translação, sem construir um card inteiro no meio do gesto.
                        allowImplicitScrolling: true,
                        clipBehavior: Clip.none,
                        children: [
                          // Cards de cada área do usuário:
                          for (final area in areas)
                            if (controllers.containsKey(area.id))
                              _CategoryCardSlot(
                                cardKey: cardKeyBuilder?.call(area.id),
                                menuKey: menuKeyBuilder?.call(area.id),
                                detailMenuKey:
                                    detailMenuKeyBuilder?.call(area.id),
                                cardHeight: cardHeight,
                                controller: controllers[area.id]!,
                                config: area.toCategoryConfig(),
                                onEditArea: () => onEditArea(area),
                              ),

                          // Card final para criar uma nova área:
                          _NewAreaCardSlot(
                            cardHeight: cardHeight,
                            onTap: onAddNewArea,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryCardSlot extends StatelessWidget {
  const _CategoryCardSlot({
    this.cardKey,
    this.menuKey,
    this.detailMenuKey,
    required this.cardHeight,
    required this.controller,
    required this.config,
    required this.onEditArea,
  });

  final GlobalKey? cardKey;
  final GlobalKey? menuKey;
  final GlobalKey? detailMenuKey;
  final double cardHeight;
  final TaskController controller;
  final dynamic config;
  final VoidCallback onEditArea;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: SizedBox(
            height: cardHeight,
            child: _buildCard(context),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(BuildContext context) {
    return PessoalCard(
      key: cardKey,
      controller: controller,
      config: config,
      onEditArea: onEditArea,
      onOpen: (cardRect) {
        return Navigator.of(context).push(
          pessoalRoute(
            controller,
            cardRect,
            config: config,
            menuKey: detailMenuKey,
          ),
        );
      },
    );
  }
}

/// Dica guiada de "puxe para o lado": puxa o card/carrossel um pouco para a
/// esquerda (revelando o card do próximo workspace, que fica à direita),
/// segura um instante e volta — uma vez, ao chegar do onboarding.
class _SwipeSection extends StatefulWidget {
  const _SwipeSection({
    required this.showHint,
    required this.child,
  });

  final bool showHint;
  final Widget child;

  static _SwipeSectionState? of(BuildContext context) =>
      context.findAncestorStateOfType<_SwipeSectionState>();

  @override
  State<_SwipeSection> createState() => _SwipeSectionState();
}

class _SwipeSectionState extends State<_SwipeSection>
    with SingleTickerProviderStateMixin {
  /// Fração pequena da largura: puxa o card para a ESQUERDA (o próximo
  /// workspace, à direita, aparece ~90 px na borda) — puxa, segura e volta.
  static const double _pull = -0.24;

  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  late final Animation<double> _fraction = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 0.0, end: _pull)
          .chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 30,
    ),
    TweenSequenceItem(tween: Tween(begin: _pull, end: _pull), weight: 10),
    TweenSequenceItem(
      tween: Tween(begin: _pull, end: 0.0)
          .chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 60,
    ),
  ]).animate(_anim);

  Timer? _startTimer;
  bool _played = false;
  bool _cancelled = false;

  /// Verdadeiro enquanto a puxada de dica está rodando.
  bool get isPlaying => _anim.isAnimating;

  /// Cancela a dica (ex.: o usuário já arrastou o carrossel por conta própria).
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _startTimer?.cancel();
    _anim.stop();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybePlay());
  }

  @override
  void didUpdateWidget(covariant _SwipeSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.showHint && !oldWidget.showHint) _maybePlay();
  }

  static bool get _isTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  void _maybePlay() {
    if (!widget.showHint || _played || !mounted) return;
    _played = true;
    if (_isTest) {
      _anim.forward();
      return;
    }
    // Um respiro para o primeiro frame assentar antes de começar.
    _startTimer = Timer(const Duration(milliseconds: 450), () {
      if (mounted && !_cancelled) _anim.forward();
    });
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return AnimatedBuilder(
          animation: _fraction,
          builder: (context, child) {
            final dx =
                _cancelled ? 0.0 : _fraction.value * constraints.maxWidth;
            return Transform.translate(
              key: const Key('swipe-hint-card'),
              offset: Offset(dx, 0),
              child: child,
            );
          },
          child: widget.child,
        );
      },
    );
  }
}

class _NewAreaCardSlot extends StatelessWidget {
  const _NewAreaCardSlot({
    required this.cardHeight,
    required this.onTap,
  });

  final double cardHeight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Container(
            height: cardHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Material(
              key: const Key('add-new-area-card'),
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: const Color(0xfff0f2f5),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.black.withValues(alpha: 0.06),
                            width: 1.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.add_rounded,
                          size: 40,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Criar nova área',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Personalize nome, ícone e o gradiente de cores para suas tarefas.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          height: 1.4,
                          color: Colors.black45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xfff5f6f8),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.touch_app_rounded,
                              size: 16,
                              color: Colors.black54,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                'Toque para começar',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
