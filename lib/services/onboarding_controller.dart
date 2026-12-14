import 'package:shared_preferences/shared_preferences.dart';

/// Controla se o onboarding já foi concluído e em qual passo o usuário parou.
///
/// Concluir o perfil (o `UserProfile`) NÃO pula o onboarding: quem decide qual
/// tela abrir é `MyApp`, consultando [isCompleted]. Se o app fechar no meio,
/// [loadStep] devolve o passo onde parou e o onboarding retoma dali.
///
/// Em testes: `SharedPreferences.setMockInitialValues({})` → onboarding aparece.
class OnboardingProgress {
  OnboardingProgress._();

  static String keyFor(String variant) => 'onboarding_completed_$variant';

  static Future<bool> isCompleted({String variant = 'v1'}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(keyFor(variant)) ?? false;
  }

  static Future<void> markCompleted({String variant = 'v1'}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(keyFor(variant), true);
  }

  static String _stepKey(String variant) => 'onboarding_step_$variant';

  /// Último passo em que o onboarding estava (para retomar de onde parou).
  static Future<int?> loadStep({String variant = 'v1'}) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_stepKey(variant));
  }

  static Future<void> saveStep(int step, {String variant = 'v1'}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_stepKey(variant), step);
  }

  static Future<void> clearStep({String variant = 'v1'}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_stepKey(variant));
  }
}
