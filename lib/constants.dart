import 'package:flutter/material.dart';

// Cores para Pessoal (amarelo para vermelho)
const kPrimaryColor = Color(0xfffecd64);
const kSecondaryColor = Color(0xffff4b6d);
const kTertiary = Color(0xfff1b454);

const kPrimaryGradientColor = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [kPrimaryColor, kSecondaryColor],
);

const kSecondaryGradientColor = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [kSecondaryColor, Color(0xff35367b)],
);

// Cores para Trabalho (azul claro para azul escuro)
const kWorkPrimaryColor = Color(0xff56ccf2);
const kWorkSecondaryColor = Color(0xff1565c0);

const kWorkGradientColor = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [kWorkPrimaryColor, kWorkSecondaryColor],
);

/// Configuração visual e temática de uma categoria macro ("Pessoal" ou "Trabalho").
class CategoryConfig {
  const CategoryConfig({
    required this.name,
    required this.icon,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gradient,
    required this.heroPrefix,
  });

  final String name;
  final IconData icon;
  final Color primaryColor;
  final Color secondaryColor;
  final LinearGradient gradient;
  final String heroPrefix;

  static const pessoal = CategoryConfig(
    name: 'Pessoal',
    icon: Icons.person,
    primaryColor: kPrimaryColor,
    secondaryColor: kSecondaryColor,
    gradient: kPrimaryGradientColor,
    heroPrefix: 'pessoal',
  );

  static const trabalho = CategoryConfig(
    name: 'Trabalho',
    icon: Icons.work_rounded,
    primaryColor: kWorkPrimaryColor,
    secondaryColor: kWorkSecondaryColor,
    gradient: kWorkGradientColor,
    heroPrefix: 'trabalho',
  );
}
