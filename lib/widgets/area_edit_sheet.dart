import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/models/area_config.dart';

/// Modal para criar ou editar uma área (nome, ícone e seleção manual de cores do gradiente).
class AreaEditSheet extends StatefulWidget {
  const AreaEditSheet({
    super.key,
    this.initialArea,
    this.canDelete = false,
  });

  /// Se nulo, estamos criando uma nova área. Se preenchido, estamos editando.
  final AreaConfig? initialArea;
  final bool canDelete;

  static Future<AreaEditResult?> show(
    BuildContext context, {
    AreaConfig? initialArea,
    bool canDelete = false,
  }) {
    return showModalBottomSheet<AreaEditResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AreaEditSheet(
        initialArea: initialArea,
        canDelete: canDelete,
      ),
    );
  }

  @override
  State<AreaEditSheet> createState() => _AreaEditSheetState();
}

sealed class AreaEditResult {}

class AreaEditSave extends AreaEditResult {
  AreaEditSave(this.area);
  final AreaConfig area;
}

class AreaEditDelete extends AreaEditResult {
  AreaEditDelete(this.areaId);
  final String areaId;
}

class _AreaEditSheetState extends State<AreaEditSheet> {
  late final TextEditingController _nameController;
  late IconData _selectedIcon;
  late Color _primaryColor;
  late Color _secondaryColor;

  bool get _isEditing => widget.initialArea != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialArea ?? AreaConfig.genericNewArea;

    _nameController = TextEditingController(
      text: _isEditing ? initial.name : '',
    );
    _selectedIcon = initial.icon;
    _primaryColor = initial.primaryColor;
    _secondaryColor = initial.secondaryColor;

    _nameController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _selectPreset(AreaColorPreset preset) {
    setState(() {
      _primaryColor = preset.primary;
      _secondaryColor = preset.secondary;
    });
  }

  void _save() {
    final rawName = _nameController.text.trim();
    final finalName = rawName.isEmpty ? 'Nova área' : rawName;

    final existing = widget.initialArea;
    // Área personalizada: o `id` acompanha o nome (chave de ordenação e de
    // seleção), mas a chave de armazenamento fica estável em `slug` — renomear
    // não perde as tarefas. Pessoal e Trabalho mantêm o id fixo.
    final id = existing == null
        ? 'area_${DateTime.now().millisecondsSinceEpoch}'
        : (existing.id == 'pessoal' || existing.id == 'trabalho')
            ? existing.id
            : 'area_${AreaConfig.slugify(finalName)}_${existing.id.split('_').last}';
    final slug = existing?.slug ??
        (existing == null ? null : AreaConfig.slugify(existing.name));

    final result = AreaConfig(
      id: id,
      slug: slug,
      name: finalName,
      icon: _selectedIcon,
      primaryColor: _primaryColor,
      secondaryColor: _secondaryColor,
    );

    Navigator.of(context).pop(AreaEditSave(result));
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Excluir área?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          'Todas as tarefas e pastas desta área serão excluídas permanentemente.',
          style: GoogleFonts.poppins(fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancelar',
              style: GoogleFonts.poppins(color: Colors.black54),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xffff4b6d),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Excluir',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      Navigator.of(context).pop(AreaEditDelete(widget.initialArea!.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;
    final displayName = _nameController.text.trim().isEmpty
        ? 'Nova área'
        : _nameController.text.trim();

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + keyboardPadding),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Indicador de arrasto no topo do sheet
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Título do Sheet
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing ? 'Editar área' : 'Criar nova área',
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.black45),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // 1. Miniatura / Preview Dinâmico do Gradiente
            Container(
              height: 70,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [_primaryColor, _secondaryColor],
                ),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: _secondaryColor.withValues(alpha: 0.25),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_selectedIcon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          'Gradiente em tempo real',
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            color: Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 2. Campo do Nome
            Text(
              'Nome da área',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              autofocus: !_isEditing,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Ex: Faculdade, Finanças, Academia...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.black38,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                filled: true,
                fillColor: const Color(0xfff5f6f8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 18),

            // 3. Seletor de Ícones
            Text(
              'Escolha um ícone',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: AreaConfig.availableIcons.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final icon = AreaConfig.availableIcons[index];
                  final isSelected = icon.codePoint == _selectedIcon.codePoint;

                  return GestureDetector(
                    onTap: () => setState(() => _selectedIcon = icon),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? _secondaryColor.withValues(alpha: 0.15)
                            : const Color(0xfff5f6f8),
                        border: Border.all(
                          color:
                              isSelected ? _secondaryColor : Colors.transparent,
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        icon,
                        color: isSelected ? _secondaryColor : Colors.black54,
                        size: 24,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 22),

            // 4. Seleção Manual da Cor do Topo
            _ColorPickerRow(
              title: 'Cor de cima (Topo)',
              selectedColor: _primaryColor,
              onColorSelected: (color) => setState(() => _primaryColor = color),
            ),
            const SizedBox(height: 18),

            // 5. Seleção Manual da Cor da Base
            _ColorPickerRow(
              title: 'Cor de baixo (Base)',
              selectedColor: _secondaryColor,
              onColorSelected: (color) =>
                  setState(() => _secondaryColor = color),
            ),
            const SizedBox(height: 20),

            // 6. Sugestões Rápidas de Gradientes Prontos
            Text(
              'Sugestões de combinações',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: AreaConfig.colorPresets.map((preset) {
                  final isSelected = preset.primary == _primaryColor &&
                      preset.secondary == _secondaryColor;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => _selectPreset(preset),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? Colors.black.withValues(alpha: 0.06)
                              : const Color(0xfff5f6f8),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected ? Colors.black87 : Colors.black12,
                            width: isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [preset.primary, preset.secondary],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              preset.name,
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 28),

            // 7. Botões de Ação
            Row(
              children: [
                if (_isEditing && widget.canDelete) ...[
                  IconButton(
                    onPressed: _confirmDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xffff4b6d),
                      size: 26,
                    ),
                    tooltip: 'Excluir área',
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: ElevatedButton(
                    onPressed: _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _secondaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      _isEditing ? 'Salvar alterações' : 'Criar área',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  const _ColorPickerRow({
    required this.title,
    required this.selectedColor,
    required this.onColorSelected,
  });

  final String title;
  final Color selectedColor;
  final ValueChanged<Color> onColorSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: selectedColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.black26, width: 1),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: AreaConfig.selectableColors.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final color = AreaConfig.selectableColors[index];
              final isSelected = color == selectedColor;
              final isLight = color.computeLuminance() > 0.55;

              return GestureDetector(
                onTap: () => onColorSelected(color),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected
                          ? Colors.black87
                          : Colors.black.withValues(alpha: 0.1),
                      width: isSelected ? 2.5 : 1,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: color.withValues(alpha: 0.35),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: isLight ? Colors.black87 : Colors.white,
                        )
                      : null,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
