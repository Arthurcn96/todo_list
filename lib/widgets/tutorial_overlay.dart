import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/constants.dart';

/// Passo de uma dica guiada com "spotlight": o alvo fica aceso (recortado no
/// escurecimento) e o resto da tela escurece.
/// Forma do recorte do spotlight em volta do alvo.
enum SpotlightShape { circle, rect }

class SpotlightStep {
  const SpotlightStep({
    required this.targetKey,
    required this.title,
    required this.message,
    this.cta,
    this.onTargetTap,
    this.shape = SpotlightShape.circle,
  });

  /// Chave global do widget que deve ficar em destaque.
  final GlobalKey targetKey;

  /// Texto curto de título (ex.: "Os seu botão de ações").
  final String title;

  /// Texto explicação do que o alvo faz.
  final String message;

  /// Texto opcional do botão (ex.: "Ver minhas ações") que conclui a dica.
  final String? cta;

  /// Ação opcional quando o usuário toca no alvo aceso (ex.: abrir o menu de
  /// verdade). Se nula, tocar no alvo apenas avança a dica.
  final VoidCallback? onTargetTap;

  /// Recorte do spotlight: círculo ao redor do alvo (ex.: foto) ou retângulo
  /// com cantos arredondados envolvendo o card inteiro.
  final SpotlightShape shape;
}

/// Overlay de dica guiada: escurece a tela e deixa visível apenas um alvo por
/// vez, com um recorte circular animado, texto contextual e um botão
/// "Entendi". Tocar fora do alvo avança; tocar no botão fecha.
///
/// Uso: `await SpotlightOverlay.show(context, steps: [...])`.
class SpotlightOverlay extends StatefulWidget {
  const SpotlightOverlay({
    super.key,
    required this.steps,
    this.onFinished,
  });

  final List<SpotlightStep> steps;
  final VoidCallback? onFinished;

  static Future<void> show(
    BuildContext context, {
    required List<SpotlightStep> steps,
    VoidCallback? onFinished,
  }) {
    if (steps.isEmpty) {
      onFinished?.call();
      return Future<void>.value();
    }
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.transparent,
      barrierLabel: 'Dica',
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (dialogContext, _, __) {
        return SpotlightOverlay(
          steps: steps,
          onFinished: () {
            Navigator.of(dialogContext).pop();
            onFinished?.call();
          },
        );
      },
    );
  }

  @override
  State<SpotlightOverlay> createState() => _SpotlightOverlayState();
}

class _SpotlightOverlayState extends State<SpotlightOverlay>
    with SingleTickerProviderStateMixin {
  int _index = 0;

  /// Anel pulsante: só anima fora de testes (em `flutter_test` um repeat
  /// prende o `pumpAndSettle`).
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  static bool get _isTest =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  double get _pulseValue => _isTest ? 0.4 : _pulse.value;

  @override
  void initState() {
    super.initState();
    if (_isTest) {
      _pulse.value = 0.4;
    } else {
      _pulse.repeat(reverse: true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshTarget());
  }

  /// Retângulo atual do alvo (atualizado a cada frame, pois a UI pode se
  /// mover — ex.: carrossel ou layout).
  Rect? _targetRect;

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  SpotlightStep get _step => widget.steps[_index];

  void _refreshTarget() {
    if (!mounted) return;
    final ctx = _step.targetKey.currentContext;
    final box = ctx?.findRenderObject() as RenderBox?;
    Rect? rect;
    if (box != null && box.attached && box.hasSize) {
      rect = box.localToGlobal(Offset.zero) & box.size;
    }
    // Alvo ainda não montou (ex.: logo após abrir a tela): tenta de novo no
    // próximo frame para o conteúdo aparecer sem depender de um rebuild.
    if (rect == null && !_retriesExhausted) {
      _retryCount++;
      if (_retryCount <= 20) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _refreshTarget());
        return;
      }
      _retriesExhausted = true;
    }
    if (rect != _targetRect) {
      setState(() => _targetRect = rect);
    }
  }

  int _retryCount = 0;
  bool _retriesExhausted = false;

  void _advance() {
    if (_index < widget.steps.length - 1) {
      setState(() {
        _index++;
        _targetRect = null;
        _retryCount = 0;
        _retriesExhausted = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) => _refreshTarget());
    } else {
      widget.onFinished?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final targetRect = _targetRect;
    final isRect = _step.shape == SpotlightShape.rect;
    final holeRect = targetRect == null
        ? Rect.zero
        : (isRect
            // Retângulo do card com uma folga generosa em volta (o card fica
            // emoldurando a área acesa com ~20 px de margem).
            ? targetRect.inflate(20)
            : Rect.fromCircle(
                center: targetRect.center,
                radius: targetRect.longestSide / 2 + 14));

    // Posição do cartão de texto: na área escura abaixo do alvo se couber;
    // senão acima.
    const cardHeight = 150.0;
    final placeBelow = holeRect.bottom + 12 < size.height - 140;
    final cardTop = placeBelow
        ? (holeRect.bottom + 16).clamp(16.0, size.height - cardHeight - 16)
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Atualiza o retângulo do alvo após o layout (antes de pintar o
        // recorte), garantindo que ele siga qualquer movimento.
        WidgetsBinding.instance.addPostFrameCallback((_) => _refreshTarget());
        return Material(
          color: Colors.transparent,
          child: Stack(
            children: [
              // Escurecimento com o alvo recortado (spotlight).
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('spotlight-barrier'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _advance,
                  child: CustomPaint(
                    key: const Key('spotlight-painter'),
                    painter: _SpotlightPainter(
                      holeRect: holeRect,
                      shape: _step.shape,
                    ),
                  ),
                ),
              ),
              // Toque no alvo: executa a ação dele (ex.: abrir o menu) ou
              // avança a dica.
              if (targetRect != null)
                Positioned.fromRect(
                  rect: holeRect,
                  child: GestureDetector(
                    key: const Key('spotlight-target'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      final tap = _step.onTargetTap;
                      if (tap != null) {
                        tap();
                        _advance();
                      } else {
                        _advance();
                      }
                    },
                    child: const SizedBox.expand(),
                  ),
                ),
              // Anel pulsante ao redor do alvo (circular) ou brilho suave nas
              // bordas (retângulo do card).
              if (targetRect != null && !isRect)
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (context, _) {
                    final t = Curves.easeInOut.transform(_pulseValue);
                    final r = holeRect.longestSide / 2 + 2 + 4 * t;
                    return Positioned(
                      left: holeRect.center.dx - r,
                      top: holeRect.center.dy - r,
                      width: r * 2,
                      height: r * 2,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white
                                  .withValues(alpha: 0.35 + 0.35 * t),
                              width: 2.5,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              // Cartão de texto contextual, sempre sobre a área escura.
              if (targetRect != null)
                Positioned(
                  left: 20,
                  right: 20,
                  top: cardTop,
                  bottom: placeBelow ? null : 24,
                  child: _TipCard(
                    key: ValueKey('spotlight-tip-$_index'),
                    step: _step,
                    isLast: _index == widget.steps.length - 1,
                    onPrimary: _advance,
                    onSkip: widget.onFinished,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SpotlightPainter extends CustomPainter {
  const _SpotlightPainter({
    required this.holeRect,
    this.shape = SpotlightShape.circle,
  });

  final Rect holeRect;
  final SpotlightShape shape;

  Offset get holeCenter => holeRect.center;
  double get holeRadius => holeRect.longestSide / 2;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = shape == SpotlightShape.rect
        ? RRect.fromRectAndRadius(holeRect, const Radius.circular(22))
        : null;
    final path = Path()..addRect(Offset.zero & size);
    if (hole != null) {
      path.addRRect(hole);
    } else {
      path.addOval(holeRect);
    }
    path.fillType = PathFillType.evenOdd;
    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.62),
    );
    if (hole == null) {
      // Halo suave em volta do buraco circular para dar profundidade.
      final r = holeRadius + 10;
      canvas.drawCircle(
        holeCenter,
        r,
        Paint()
          ..shader = ui.Gradient.radial(
            holeCenter,
            r,
            [
              Colors.white.withValues(alpha: 0.0),
              Colors.white.withValues(alpha: 0.10),
              Colors.white.withValues(alpha: 0.0),
            ],
            [0.0, 0.92, 1.0],
          ),
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(holeRect.inflate(3), const Radius.circular(34)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white.withValues(alpha: 0.4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter oldDelegate) =>
      oldDelegate.holeRect != holeRect || oldDelegate.shape != shape;
}

class _TipCard extends StatelessWidget {
  const _TipCard({
    super.key,
    required this.step,
    required this.isLast,
    required this.onPrimary,
    required this.onSkip,
  });

  final SpotlightStep step;
  final bool isLast;
  final VoidCallback onPrimary;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  step.title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                    height: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            step.message,
            style: GoogleFonts.poppins(
              fontSize: 13,
              height: 1.4,
              color: Colors.black54,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextButton(
                  key: const Key('spotlight-skip'),
                  onPressed: onSkip,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.black45,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                  child: Text(
                    'Pular',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: (step.cta?.length ?? 0) > 12 ? 3 : 2,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: kPrimaryGradientColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: ElevatedButton(
                    key: const Key('spotlight-primary'),
                    onPressed: () {
                      final tap = step.onTargetTap;
                      if (tap != null && step.cta != null) {
                        onPrimary(); // fecha o overlay
                        tap();
                      } else {
                        onPrimary();
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size.fromHeight(46),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        step.cta ?? (isLast ? 'Entendi' : 'Próximo'),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
