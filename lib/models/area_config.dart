import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:todo_list/constants.dart';

/// Configuração visual e temática de uma área/categoria (Pessoal, Trabalho, Faculdade, etc.).
class AreaConfig {
  const AreaConfig({
    required this.id,
    this.slug,
    required this.name,
    required this.icon,
    required this.primaryColor,
    required this.secondaryColor,
  });

  final String id;
  final String name;
  final IconData icon;
  final Color primaryColor;
  final Color secondaryColor;

  /// Identificador estável (não muda se o nome for editado depois). Usado
  /// pela chave de armazenamento das áreas criadas pelo usuário; `id` pode
  /// ser reatribuído quando o nome muda.
  final String? slug;

  LinearGradient get gradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [primaryColor, secondaryColor],
      );

  String get heroPrefix => id;

  static String slugify(String name) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'ã': 'a',
      'â': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'õ': 'o',
      'ô': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
    };
    final buffer = StringBuffer();
    for (final char in name.toLowerCase().split('')) {
      buffer.write(accents[char] ?? char);
    }
    final cleaned = buffer
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return cleaned.isEmpty ? 'area' : cleaned;
  }

  /// Chave estável para áreas criadas pelo usuário (sem o prefixo `area_`
  /// para não duplicar chaves antigas salvas com o `id`).
  String get _customKey {
    final raw = slug ?? 'area_${slugify(name)}';
    return raw.startsWith('area_') ? raw.substring(5) : raw;
  }

  String get storageKey => id == 'pessoal'
      ? 'todo_list_state_v1'
      : id == 'trabalho'
          ? 'todo_list_trabalho_state_v1'
          : 'todo_list_area_${_customKey}_state_v1';

  CategoryConfig toCategoryConfig() => CategoryConfig(
        name: name,
        icon: icon,
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        gradient: gradient,
        heroPrefix: heroPrefix,
      );

  AreaConfig copyWith({
    String? id,
    String? slug,
    String? name,
    IconData? icon,
    Color? primaryColor,
    Color? secondaryColor,
  }) {
    return AreaConfig(
      id: id ?? this.id,
      slug: slug ?? this.slug,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      primaryColor: primaryColor ?? this.primaryColor,
      secondaryColor: secondaryColor ?? this.secondaryColor,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'name': name,
        'iconCode': icon.codePoint,
        'primaryColor': primaryColor.toARGB32(),
        'secondaryColor': secondaryColor.toARGB32(),
      };

  factory AreaConfig.fromJson(Map<String, dynamic> json) {
    final code = json['iconCode'] as int? ?? Icons.folder_rounded.codePoint;
    final icon = _resolveIcon(code);

    return AreaConfig(
      id: json['id'] as String? ??
          'area_${DateTime.now().millisecondsSinceEpoch}',
      slug: json['slug'] as String?,
      name: json['name'] as String? ?? 'Nova área',
      icon: icon,
      primaryColor: Color(json['primaryColor'] as int? ?? 0xff8a9ba8),
      secondaryColor: Color(json['secondaryColor'] as int? ?? 0xff485563),
    );
  }

  static IconData _resolveIcon(int code) {
    for (final icon in availableIcons) {
      if (icon.codePoint == code) return icon;
    }
    return Icons.folder_rounded;
  }

  static const pessoal = AreaConfig(
    id: 'pessoal',
    name: 'Pessoal',
    icon: Icons.person,
    primaryColor: kPrimaryColor,
    secondaryColor: kSecondaryColor,
  );

  static const trabalho = AreaConfig(
    id: 'trabalho',
    name: 'Trabalho',
    icon: Icons.work_rounded,
    primaryColor: kWorkPrimaryColor,
    secondaryColor: kWorkSecondaryColor,
  );

  static const genericNewArea = AreaConfig(
    id: '',
    name: 'Nova área',
    icon: Icons.folder_rounded,
    primaryColor: Color(0xff8a9ba8),
    secondaryColor: Color(0xff485563),
  );

  static List<AreaConfig> defaultAreas() => [pessoal, trabalho];

  static const _storageKey = 'todo_list_custom_areas_v1';

  static Future<List<AreaConfig>> loadAreas() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      return defaultAreas();
    }

    try {
      final list = jsonDecode(raw);
      if (list is List && list.isNotEmpty) {
        return list
            .map(
                (e) => AreaConfig.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      }
    } catch (_) {}

    return defaultAreas();
  }

  static Future<void> saveAreas(List<AreaConfig> areas) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(areas.map((a) => a.toJson()).toList());
    await prefs.setString(_storageKey, raw);
  }

  /// Ícones disponíveis para seleção pelo usuário.
  static const List<IconData> availableIcons = [
    Icons.folder_rounded,
    Icons.person,
    Icons.work_rounded,
    Icons.school_rounded,
    Icons.fitness_center_rounded,
    Icons.favorite_rounded,
    Icons.menu_book_rounded,
    Icons.code_rounded,
    Icons.flight_rounded,
    Icons.home_rounded,
    Icons.shopping_cart_rounded,
    Icons.account_balance_wallet_rounded,
    Icons.sports_esports_rounded,
    Icons.palette_rounded,
    Icons.music_note_rounded,
    Icons.star_rounded,
    Icons.lightbulb_rounded,
    Icons.local_cafe_rounded,
  ];

  /// Presets de cores em pares (primaryColor, secondaryColor) para o gradiente.
  static const List<AreaColorPreset> colorPresets = [
    AreaColorPreset(
      name: 'Cinza Neutro',
      primary: Color(0xff8a9ba8),
      secondary: Color(0xff485563),
    ),
    AreaColorPreset(
      name: 'Pessoal (Laranja/Rosa)',
      primary: kPrimaryColor,
      secondary: kSecondaryColor,
    ),
    AreaColorPreset(
      name: 'Trabalho (Azul)',
      primary: kWorkPrimaryColor,
      secondary: kWorkSecondaryColor,
    ),
    AreaColorPreset(
      name: 'Roxo & Rosa',
      primary: Color(0xffb06ab3),
      secondary: Color(0xff4568dc),
    ),
    AreaColorPreset(
      name: 'Verde Menta & Esmeralda',
      primary: Color(0xff43e97b),
      secondary: Color(0xff38f9d7),
    ),
    AreaColorPreset(
      name: 'Pôr do Sol',
      primary: Color(0xffff9a8b),
      secondary: Color(0xffff6a88),
    ),
    AreaColorPreset(
      name: 'Dourado Âmbar',
      primary: Color(0xfff6d365),
      secondary: Color(0xfffda085),
    ),
    AreaColorPreset(
      name: 'Grafite & Noite',
      primary: Color(0xff434343),
      secondary: Color(0xff000000),
    ),
  ];

  /// Paleta curada de cores selecionáveis individualmente para Topo e Base.
  static const List<Color> selectableColors = [
    Color(0xff8a9ba8), // Cinza ardósia
    Color(0xff485563), // Grafite
    Color(0xff212121), // Preto
    Color(0xfffecd64), // Amarelo
    Color(0xffff9f43), // Laranja
    Color(0xffff6b6b), // Coral
    Color(0xffff4b6d), // Carmim
    Color(0xffff2d55), // Magenta
    Color(0xffb06ab3), // Lilás
    Color(0xff6c5ce7), // Roxo elétrico
    Color(0xff4568dc), // Azul índigo
    Color(0xff56ccf2), // Azul céu
    Color(0xff1565c0), // Azul royal
    Color(0xff00d2d3), // Turquesa
    Color(0xff10ac84), // Esmeralda
    Color(0xff2ed573), // Verde vivo
    Color(0xff6c1d45), // Vinho
  ];
}

class AreaColorPreset {
  const AreaColorPreset({
    required this.name,
    required this.primary,
    required this.secondary,
  });

  final String name;
  final Color primary;
  final Color secondary;
}
