import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/area_config.dart';
import 'package:todo_list/models/user_profile.dart';

class AppBackup {
  const AppBackup({
    required this.hasProfile,
    required this.userName,
    required this.photoBytes,
    required this.areas,
    required this.controllerStates,
  });

  /// Backups gerados fora do app (ex.: importação preparada à mão) podem não
  /// ter perfil; nesse caso, o nome e a foto atuais são preservados.
  final bool hasProfile;
  final String? userName;
  final Uint8List? photoBytes;
  final List<AreaConfig> areas;

  /// Estado bruto de cada `TaskController` (o mesmo JSON salvo em prefs).
  final Map<String, Map<String, dynamic>> controllerStates;

  int get taskCount {
    var total = 0;
    for (final state in controllerStates.values) {
      final groups = state['groups'];
      if (groups is! List) continue;
      for (final group in groups) {
        if (group is Map && group['tasks'] is List) {
          total += (group['tasks'] as List).length;
        }
      }
    }
    return total;
  }
}

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

class BackupService {
  const BackupService._();

  static const _backupFileName = 'todo_list_backup.json';
  static const _formatVersion = 1;

  /// Monta o .zip com o JSON do backup e a foto do perfil.
  static Future<Uint8List> createArchive({
    required String userName,
    required Uint8List? photoBytes,
    required List<AreaConfig> areas,
    required Map<String, TaskController> controllers,
  }) async {
    final photoFileName = _photoFileName(photoBytes);
    final payload = <String, dynamic>{
      'app': 'todo_list',
      'format': _formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': {
        'name': userName,
        if (photoFileName != null) 'photo': photoFileName,
      },
      'areas': areas.map((area) => area.toJson()).toList(),
      'controllers': {
        for (final entry in controllers.entries)
          entry.key: entry.value.toJson(),
      },
    };

    final archive = Archive();
    archive.addFile(
      ArchiveFile.string(
        _backupFileName,
        const JsonEncoder.withIndent('  ').convert(payload),
      ),
    );
    if (photoBytes != null && photoFileName != null) {
      archive.addFile(ArchiveFile.bytes(photoFileName, photoBytes));
    }

    return ZipEncoder().encodeBytes(archive);
  }

  /// Lê um .zip exportado por este app.
  static Future<AppBackup> readArchive(Uint8List bytes) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw const BackupException(
        'Não foi possível abrir o arquivo. Escolha um backup .zip.',
      );
    }

    final files = <String, ArchiveFile>{
      for (final file in archive.files)
        if (file.isFile) _baseName(file.name): file,
    };

    final backupFile = files[_backupFileName];
    if (backupFile == null) {
      throw const BackupException(
        'Backup não reconhecido. Use um .zip exportado por este app.',
      );
    }

    return _readAppBackup(backupFile, files);
  }

  /// Grava o backup completo no armazenamento local.
  static Future<void> apply(AppBackup backup) async {
    await AreaConfig.saveAreas(backup.areas);
    final prefs = await SharedPreferences.getInstance();

    for (final area in backup.areas) {
      final state = backup.controllerStates[area.id];
      if (state == null) {
        await prefs.remove(area.storageKey);
      } else {
        await prefs.setString(area.storageKey, jsonEncode(state));
      }
    }

    final userName = backup.userName;
    if (userName != null) {
      await UserProfile.save(
        name: userName,
        photoBytes: backup.photoBytes,
      );
    }
  }

  static AppBackup _readAppBackup(
    ArchiveFile backupFile,
    Map<String, ArchiveFile> files,
  ) {
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(backupFile.readBytes() ?? const []));
    } catch (_) {
      throw const BackupException('O backup está corrompido.');
    }

    if (decoded is! Map) {
      throw const BackupException('O backup está corrompido.');
    }

    final json = Map<String, dynamic>.from(decoded);
    if (json['app'] != 'todo_list') {
      throw const BackupException('Este arquivo não é um backup deste app.');
    }

    final format = (json['format'] as num?)?.toInt() ?? 0;
    if (format > _formatVersion) {
      throw const BackupException(
        'Este backup foi criado por uma versão mais nova do app.',
      );
    }

    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : null;

    final areas = <AreaConfig>[];
    final rawAreas = json['areas'];
    if (rawAreas is List) {
      for (final item in rawAreas) {
        if (item is! Map) continue;
        final area = AreaConfig.fromJson(Map<String, dynamic>.from(item));
        if (area.id.trim().isEmpty) continue;
        if (areas.any((existing) => existing.id == area.id)) continue;
        areas.add(area);
      }
    }
    if (areas.isEmpty) {
      throw const BackupException('O backup não contém áreas.');
    }

    final controllerStates = <String, Map<String, dynamic>>{};
    final rawControllers = json['controllers'];
    if (rawControllers is Map) {
      for (final entry in rawControllers.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        controllerStates[entry.key as String] =
            Map<String, dynamic>.from(entry.value as Map);
      }
    }

    Uint8List? photoBytes;
    String? userName;
    if (profile != null) {
      final rawName = (profile['name'] as String?)?.trim();
      userName = (rawName == null || rawName.isEmpty) ? 'Você' : rawName;

      final photoName = profile['photo'];
      if (photoName is String) {
        final photoFile = files[_baseName(photoName)];
        photoBytes = photoFile?.readBytes();
      }
    }

    return AppBackup(
      hasProfile: profile != null,
      userName: userName,
      photoBytes: photoBytes,
      areas: areas,
      controllerStates: controllerStates,
    );
  }

  static String? _photoFileName(Uint8List? photoBytes) {
    if (photoBytes == null || photoBytes.isEmpty) return null;
    final isPng = photoBytes.length >= 8 &&
        photoBytes[0] == 0x89 &&
        photoBytes[1] == 0x50 &&
        photoBytes[2] == 0x4E &&
        photoBytes[3] == 0x47;
    return isPng ? 'perfil.png' : 'perfil.jpg';
  }

  static String _baseName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final slash = normalized.lastIndexOf('/');
    return slash == -1 ? normalized : normalized.substring(slash + 1);
  }
}
