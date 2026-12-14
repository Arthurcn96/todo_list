import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/user_profile.dart';
import 'package:todo_list/screens/login/photo_crop_screen.dart';
import 'package:todo_list/services/backup_service.dart';
import 'package:todo_list/widgets/tutorial_overlay.dart';

class ProfileEditResult {
  const ProfileEditResult({
    required this.name,
    this.photoBytes,
    this.restoredBackup = false,
  });

  final String name;
  final Uint8List? photoBytes;
  final bool restoredBackup;
}

/// Tela de perfil: altera nome/foto e exporta/importa backups.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.userName,
    this.photoBytes,
    required this.areas,
    required this.controllers,
    this.showTutorial = false,
  });

  final String userName;
  final Uint8List? photoBytes;
  final List<AreaConfig> areas;
  final Map<String, TaskController> controllers;

  /// Ao abrir pela dica guiada da home: mostra o spotlight explicando o que
  /// dá para fazer aqui (foto, nome, backup).
  final bool showTutorial;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.userName,
  );
  final ImagePicker _picker = ImagePicker();
  final GlobalKey _avatarKey = GlobalKey();
  final GlobalKey _backupKey = GlobalKey();

  late Uint8List? _photoBytes = widget.photoBytes;
  bool _pickingPhoto = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.showTutorial) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startTutorial();
      });
    }
  }

  Future<void> _startTutorial() async {
    if (!mounted) return;
    // Espera o layout do perfil assentar (o alvo precisa do contexto/render).
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
    }
    if (!mounted) return;
    await SpotlightOverlay.show(
      context,
      steps: [
        SpotlightStep(
          targetKey: _avatarKey,
          title: 'Sua foto e seu nome',
          message: 'Toque na foto para trocar. O nome fica no campo abaixo — '
              'é assim que aparecemos na tela inicial.',
        ),
        SpotlightStep(
          targetKey: _backupKey,
          title: 'Backup em .zip',
          message: 'Exporte tudo (tarefas, pastas, cores e foto) num arquivo '
              '.zip para guardar ou levar para outro aparelho. Para voltar, '
              'use "Importar backup".',
        ),
      ],
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto || _busy) return;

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
      if (mounted) _showSnack('Não foi possível carregar a foto.');
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      _showSnack('Digite seu nome para continuar.');
      return;
    }

    setState(() => _busy = true);
    try {
      await UserProfile.save(name: name, photoBytes: _photoBytes);
      if (!mounted) return;

      Navigator.of(context).pop(
        ProfileEditResult(name: name, photoBytes: _photoBytes),
      );
    } catch (_) {
      if (mounted) _showSnack('Não foi possível salvar o perfil.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportBackup() async {
    if (_busy) return;

    setState(() => _busy = true);
    try {
      final name = _nameController.text.trim();
      final bytes = await BackupService.createArchive(
        userName: name.isEmpty ? widget.userName : name,
        photoBytes: _photoBytes,
        areas: widget.areas,
        controllers: widget.controllers,
      );

      final now = DateTime.now();
      final stamp = '${now.year}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';

      final uri = await FilePicker.saveFile(
        dialogTitle: 'Salvar backup',
        fileName: 'todo_list_backup_$stamp.zip',
        bytes: bytes,
        mimeType: 'application/zip',
      );

      if (!mounted) return;
      if (uri != null) {
        _showSnack('Backup exportado com sucesso.');
      }
    } catch (_) {
      if (mounted) _showSnack('Não foi possível exportar o backup.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    if (_busy) return;

    final picked = await FilePicker.pickFile(
      dialogTitle: 'Escolher backup (.zip)',
      type: FileType.any,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      final backup = await BackupService.readArchive(bytes);
      if (!mounted) return;

      await _restoreAppBackup(backup);
    } on BackupException catch (error) {
      if (mounted) _showSnack(error.message);
    } catch (_) {
      if (mounted) _showSnack('Não foi possível importar o backup.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreAppBackup(AppBackup backup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Restaurar backup',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'O backup tem ${backup.areas.length} '
          '${backup.areas.length == 1 ? 'área' : 'áreas'} e '
          '${backup.taskCount} tarefas.\n\n'
          'Restaurar substitui todas as tarefas, pastas, áreas'
          '${backup.hasProfile ? ' e o perfil' : ''} atuais. Quer continuar?',
          style: GoogleFonts.poppins(fontSize: 14, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Restaurar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    await BackupService.apply(backup);
    if (!mounted) return;

    final currentName = _nameController.text.trim();
    Navigator.of(context).pop(
      ProfileEditResult(
        name: backup.userName ??
            (currentName.isEmpty ? widget.userName : currentName),
        photoBytes: backup.hasProfile ? backup.photoBytes : _photoBytes,
        restoredBackup: true,
      ),
    );
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ));

    return Stack(
      children: [
        Scaffold(
          backgroundColor: const Color(0xFFFAF7F0),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: const Icon(
                                Icons.arrow_back_ios_new_rounded,
                                size: 20,
                              ),
                              tooltip: 'Voltar',
                            ),
                            Expanded(
                              child: Text(
                                'Editar Perfil',
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Center(child: _buildAvatar()),
                        Center(
                          child: TextButton(
                            onPressed:
                                _pickingPhoto || _busy ? null : _pickPhoto,
                            child: Text(
                              _photoBytes == null
                                  ? 'Escolher foto'
                                  : 'Trocar foto',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: kSecondaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _FormSection(
                          title: 'Dados pessoais',
                          child: TextField(
                            key: const Key('name-field'),
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _save(),
                            style: GoogleFonts.poppins(color: Colors.black87),
                            decoration: InputDecoration(
                              labelText: 'Seu nome',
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
                        ),
                        const SizedBox(height: 16),
                        KeyedSubtree(
                          key: _backupKey,
                          child: _FormSection(
                            title: 'Backup',
                            subtitle: 'Leve suas tarefas, pastas, cores e foto '
                                'para outro aparelho.',
                            child: Column(
                              children: [
                                _BackupAction(
                                  key: const Key('backup-export'),
                                  icon: Icons.file_download_outlined,
                                  title: 'Exportar backup',
                                  subtitle:
                                      'Salvar um .zip com todos os seus dados',
                                  onTap: _busy ? null : _exportBackup,
                                ),
                                const Divider(height: 8),
                                _BackupAction(
                                  key: const Key('backup-import'),
                                  icon: Icons.file_upload_outlined,
                                  title: 'Importar backup',
                                  subtitle:
                                      'Restaurar este app ou trazer tarefas '
                                      'do app antigo',
                                  onTap: _busy ? null : _importBackup,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: kPrimaryGradientColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ElevatedButton(
                      key: const Key('start-button'),
                      onPressed: _busy ? null : _save,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: Colors.transparent,
                        disabledForegroundColor: Colors.white70,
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
                            'Salvar',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.check_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_busy)
          const Positioned.fill(
            child: ColoredBox(
              color: Colors.black26,
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _buildAvatar() {
    return GestureDetector(
      key: _avatarKey,
      onTap: _pickingPhoto || _busy ? null : _pickPhoto,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: kPrimaryColor, width: 3),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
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
                    color: kSecondaryColor,
                    size: 36,
                  )
                : null,
          ),
          Container(
            padding: const EdgeInsets.all(7),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: kSecondaryColor,
            ),
            child: const Icon(
              Icons.edit_rounded,
              size: 18,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    this.subtitle,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.black54,
                height: 1.4,
              ),
            ),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _BackupAction extends StatelessWidget {
  const _BackupAction({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: kPrimaryColor.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: kSecondaryColor),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.black54,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.black38),
          ],
        ),
      ),
    );
  }
}
