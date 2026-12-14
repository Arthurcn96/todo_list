import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/login/photo_crop_screen.dart';
import 'package:todo_list/screens/onboarding/onboarding_screen.dart';
import 'package:todo_list/screens/principal/principal_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.controller,
    this.initialName,
    this.initialPhotoBytes,
    this.isEditing = false,
    this.startOnboarding = true,
  });

  final TaskController controller;
  final String? initialName;
  final Uint8List? initialPhotoBytes;
  final bool isEditing;

  /// Primeiro acesso: depois do perfil abre o onboarding completo. Se falso
  /// (onboarding já concluído, só o perfil foi apagado), vai direto à home.
  final bool startOnboarding;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialName,
  );
  final ImagePicker _picker = ImagePicker();

  late Uint8List? _photoBytes = widget.initialPhotoBytes;
  bool _pickingPhoto = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto) return;

    setState(() => _pickingPhoto = true);

    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        imageQuality: 85,
      );

      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (!mounted) return;

      final croppedBytes = await Navigator.of(context).push<Uint8List>(
        MaterialPageRoute(
          builder: (_) => PhotoCropScreen(imageBytes: bytes),
        ),
      );

      if (!mounted || croppedBytes == null) return;

      setState(() => _photoBytes = croppedBytes);
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível carregar a foto.')),
      );
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _start() async {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Digite seu nome para continuar.')),
      );
      return;
    }

    await UserProfile.save(name: name, photoBytes: _photoBytes);
    if (!mounted) return;

    if (widget.isEditing) {
      // Retorna os dados editados para a tela principal
      Navigator.of(context).pop({
        'userName': name,
        'photoBytes': _photoBytes,
      });
      return;
    }

    if (widget.startOnboarding) {
      // Primeiro acesso: depois do perfil vem o onboarding completo (que, ao
      // terminar, leva para a tela principal já personalizada).
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => OnboardingScreen(
            controller: widget.controller,
            initialName: name,
            initialPhotoBytes: _photoBytes,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HomeScreen(
          userName: name,
          photoBytes: _photoBytes,
          controller: widget.controller,
        ),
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
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(child: _buildAvatar()),
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      onPressed: _pickingPhoto ? null : _pickPhoto,
                      child: Text(
                        _photoBytes == null ? 'Escolher foto' : 'Trocar foto',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.isEditing ? 'Editar Perfil' : 'Bem-vindo!',
                    style: GoogleFonts.poppins(
                      fontSize: 38,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    widget.isEditing
                        ? 'Atualize seu nome ou altere sua foto.'
                        : 'Só precisamos do seu nome e de uma foto.',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _buildFormCard(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar() {
    return GestureDetector(
      onTap: _pickingPhoto ? null : _pickPhoto,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 120,
            height: 120,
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
                    size: 40,
                  )
                : null,
          ),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: const Icon(
              Icons.edit_rounded,
              size: 18,
              color: kSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(22),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Seu nome',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.black45,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('name-field'),
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _start(),
            style: GoogleFonts.poppins(color: Colors.black87),
            decoration: InputDecoration(
              hintText: 'Como podemos te chamar?',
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
          const SizedBox(height: 20),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: kPrimaryGradientColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ElevatedButton(
              key: const Key('start-button'),
              onPressed: _start,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                shadowColor: Colors.transparent,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.isEditing ? 'Salvar' : 'Começar',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    widget.isEditing
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
