import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class DefaultWelcome extends StatelessWidget {
  const DefaultWelcome({
    super.key,
    required this.userName,
    this.photoBytes,
    this.pendingTasks,
    this.onTapAvatar,
    this.avatarKey,
    this.onFirstAvatarTap,
  });

  /// Chamado uma vez no primeiro toque na foto (ex.: abrir a dica guiada
  /// do perfil). Se retornar `true`, consome o toque.
  final bool Function()? onFirstAvatarTap;

  final String userName;
  final Uint8List? photoBytes;
  final int? pendingTasks;
  final VoidCallback? onTapAvatar;

  /// Chave para a dica guiada localizar a foto do perfil.
  final GlobalKey? avatarKey;

  String get _tasksLabel {
    final pending = pendingTasks;
    if (pending == null) return "Você tem # tarefas para hoje.";
    if (pending == 0) return "Tudo em dia por hoje.";
    if (pending == 1) return "Você tem 1 tarefa para hoje.";

    return "Você tem $pending tarefas para hoje.";
  }

  static const _weekdays = [
    'seg',
    'ter',
    'qua',
    'qui',
    'sex',
    'sáb',
    'dom',
  ];

  static const _months = [
    'janeiro',
    'fevereiro',
    'março',
    'abril',
    'maio',
    'junho',
    'julho',
    'agosto',
    'setembro',
    'outubro',
    'novembro',
    'dezembro',
  ];

  String get _dateLabel {
    final now = DateTime.now();
    final weekday = _weekdays[now.weekday - 1];
    final month = _months[now.month - 1];

    return '$weekday, ${now.day} de $month'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _dateLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.white.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w500,
                      letterSpacing: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    "Olá, $userName",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 32,
                      height: 1.1,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            _buildAvatar(),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          "Hoje é um ótimo dia.",
          style: GoogleFonts.poppins(
            fontSize: 14.5,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, animation) {
            return FadeTransition(opacity: animation, child: child);
          },
          child: Text(
            _tasksLabel,
            key: ValueKey(_tasksLabel),
            style: GoogleFonts.poppins(
              fontSize: 15.5,
              height: 1.3,
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAvatar() {
    return KeyedSubtree(
      key: avatarKey,
      child: GestureDetector(
        key: const Key('profile-avatar-button'),
        onTap: () {
          final consumed = onFirstAvatarTap?.call() ?? false;
          if (!consumed) onTapAvatar?.call();
        },
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.22),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.75),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
            image: photoBytes == null
                ? null
                : DecorationImage(
                    fit: BoxFit.cover,
                    image: MemoryImage(photoBytes!),
                  ),
          ),
          child: photoBytes == null
              ? const Icon(Icons.person_rounded, color: Colors.white, size: 30)
              : null,
        ),
      ),
    );
  }
}
