import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:todo_list/models/area_config.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('renomear área personalizada mantém a chave de armazenamento', () {
    final created = AreaConfig(
      id: 'area_estudos_1',
      slug: 'estudos',
      name: 'Estudos',
      icon: AreaConfig.genericNewArea.icon,
      primaryColor: AreaConfig.genericNewArea.primaryColor,
      secondaryColor: AreaConfig.genericNewArea.secondaryColor,
    );
    final renamed = created.copyWith(name: 'Faculdade', slug: 'estudos');

    expect(renamed.slug, 'estudos');
    expect(renamed.storageKey, created.storageKey);
    expect(renamed.storageKey, 'todo_list_area_estudos_state_v1');

    // slug vazio/estranho é normalizado e não duplica o prefixo
    final noSlug = AreaConfig(
      id: 'area_área x_9',
      name: 'Área X',
      icon: AreaConfig.genericNewArea.icon,
      primaryColor: AreaConfig.genericNewArea.primaryColor,
      secondaryColor: AreaConfig.genericNewArea.secondaryColor,
    );
    expect(noSlug.storageKey, 'todo_list_area_area_x_state_v1');
    expect(AreaConfig.slugify('Café com Açúcar'), 'cafe_com_acucar');
  });

  test('persistência de áreas preserva o slug', () async {
    final areas = [
      AreaConfig.pessoal,
      AreaConfig.trabalho,
      AreaConfig(
        id: 'area_estudos_1',
        slug: 'estudos',
        name: 'Estudos',
        icon: AreaConfig.genericNewArea.icon,
        primaryColor: AreaConfig.genericNewArea.primaryColor,
        secondaryColor: AreaConfig.genericNewArea.secondaryColor,
      ),
    ];
    await AreaConfig.saveAreas(areas);

    final loaded = await AreaConfig.loadAreas();
    expect(
        loaded.map((a) => a.name).toList(), ['Pessoal', 'Trabalho', 'Estudos']);
    expect(loaded[2].slug, 'estudos');
    expect(loaded[2].storageKey, 'todo_list_area_estudos_state_v1');
  });
}
