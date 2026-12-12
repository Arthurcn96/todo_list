import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/constants.dart';

class PhotoCropScreen extends StatefulWidget {
  const PhotoCropScreen({super.key, required this.imageBytes});

  final Uint8List imageBytes;

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  static const double _childSizeFactor = 1.35;
  static const double _minScale = 1 / _childSizeFactor;

  final GlobalKey _boundaryKey = GlobalKey();
  final TransformationController _controller = TransformationController();

  double? _aspectRatio;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadImageSize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadImageSize() async {
    try {
      final codec = await ui.instantiateImageCodec(widget.imageBytes);
      final frame = await codec.getNextFrame();
      final width = frame.image.width.toDouble();
      final height = frame.image.height.toDouble();
      frame.image.dispose();
      codec.dispose();

      if (!mounted) return;

      final aspectRatio = width / height;
      final viewport = _viewportFor(MediaQuery.sizeOf(context));
      final childSize = _childSize(viewport, aspectRatio);

      _controller.value = Matrix4.identity()
        ..translate(
          (viewport - childSize.width) / 2,
          (viewport - childSize.height) / 2,
        );

      setState(() => _aspectRatio = aspectRatio);
    } catch (_) {
      if (!mounted) return;
      setState(() => _aspectRatio = 1);
    }
  }

  double _viewportFor(Size screen) {
    final available = math.min(
      screen.width - 56,
      screen.height * 0.45,
    );

    return math.min(300.0, math.max(160.0, available));
  }

  Size _childSize(double viewport, double aspectRatio) {
    final base = viewport * _childSizeFactor;

    if (aspectRatio >= 1) {
      return Size(base, base / aspectRatio);
    }

    return Size(base * aspectRatio, base);
  }

  Future<void> _save() async {
    if (_saving) return;

    setState(() => _saving = true);

    try {
      await WidgetsBinding.instance.endOfFrame;

      final boundary =
          _boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;

      if (boundary == null) return;

      final image = await boundary.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (data == null || !mounted) return;

      Navigator.of(context).pop(data.buffer.asUint8List());
    } catch (_) {
      if (!mounted) return;

      setState(() => _saving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível preparar a foto.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final aspectRatio = _aspectRatio;
    final viewport = _viewportFor(MediaQuery.sizeOf(context));

    return Scaffold(
      backgroundColor: const Color(0xFF1D1C22),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: Center(
                    child: aspectRatio == null
                        ? const CircularProgressIndicator(color: kPrimaryColor)
                        : _buildCropPreview(viewport, aspectRatio),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Column(
                    children: [
                      Text(
                        'Arraste para ajustar e use dois dedos para dar zoom.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Colors.white60,
                        ),
                      ),
                      const SizedBox(height: 18),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: kPrimaryGradientColor,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: ElevatedButton(
                          key: const Key('use-photo-button'),
                          onPressed: _saving ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            shadowColor: Colors.transparent,
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            'Usar foto',
                            style: GoogleFonts.poppins(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_saving)
              Container(
                color: Colors.black45,
                alignment: Alignment.center,
                child: const CircularProgressIndicator(color: kPrimaryColor),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Cancelar',
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
          Expanded(
            child: Text(
              'Ajustar foto',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _buildCropPreview(double viewport, double aspectRatio) {
    final childSize = _childSize(viewport, aspectRatio);

    return RepaintBoundary(
      key: _boundaryKey,
      child: ClipOval(
        child: SizedBox(
          width: viewport,
          height: viewport,
          child: InteractiveViewer(
            transformationController: _controller,
            constrained: false,
            boundaryMargin: EdgeInsets.zero,
            minScale: _minScale,
            maxScale: 5,
            clipBehavior: Clip.hardEdge,
            child: SizedBox(
              width: childSize.width,
              height: childSize.height,
              child: Image.memory(
                widget.imageBytes,
                fit: BoxFit.fill,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
