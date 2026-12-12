import 'dart:math' as math;
import 'dart:typed_data';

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
    required this.categoryPageOffset,
    required this.onAddNewArea,
    required this.onEditArea,
  });

  final String userName;
  final Uint8List? photoBytes;
  final VoidCallback? onTapAvatar;
  final List<AreaConfig> areas;
  final Map<String, TaskController> controllers;
  final PageController categoryPageController;
  final double categoryPageOffset;
  final VoidCallback onAddNewArea;
  final void Function(AreaConfig area) onEditArea;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Cabeçalho de saudação FIXO no topo (nunca desliza horizontalmente!)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: ListenableBuilder(
            listenable: Listenable.merge(controllers.values.toList()),
            builder: (context, _) {
              final activeIndex =
                  categoryPageOffset.round().clamp(0, areas.length);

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
              );
            },
          ),
        ),

        // 2. Área inferior com o PageView ocupando de ponta a ponta da tela
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cardWidth = constraints.maxWidth - 40;
              final maxCardHeight =
                  math.max(240.0, constraints.maxHeight - 40);
              final cardHeight = math.min(
                math.max(cardWidth * 1.3, 320.0),
                math.min(500.0, maxCardHeight),
              );

              return PageView(
                key: const Key('home-category-page-view'),
                controller: categoryPageController,
                physics: const ClampingScrollPhysics(),
                clipBehavior: Clip.none,
                children: [
                  // Cards de cada área do usuário:
                  for (final area in areas)
                    if (controllers.containsKey(area.id))
                      _CategoryCardSlot(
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
    required this.cardHeight,
    required this.controller,
    required this.config,
    required this.onEditArea,
  });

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
            child: PessoalCard(
              controller: controller,
              config: config,
              onEditArea: onEditArea,
              onOpen: (cardRect) {
                return Navigator.of(context).push(
                  pessoalRoute(
                    controller,
                    cardRect,
                    config: config,
                  ),
                );
              },
            ),
          ),
        ),
      ],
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
                            Text(
                              'Toque para começar',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: Colors.black54,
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
