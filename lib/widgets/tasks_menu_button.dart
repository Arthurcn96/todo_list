import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:todo_list/constants.dart';
import 'package:todo_list/controllers/task_controller.dart';
import 'package:todo_list/models/task_group.dart';

/// Menu dos três pontinhos: esconder tarefas e gerenciar as pastas.
class TasksMenuButton extends StatelessWidget {
  const TasksMenuButton({
    super.key,
    required this.controller,
    this.color = Colors.black26,
    this.size = 26,
    this.showHiddenOption = true,
    this.showHideCompletedOption = false,
    this.onEditArea,
  });

  final TaskController controller;
  final Color color;
  final double size;

  /// O esconder (blur) vale só para o card da tela principal; na tela aberta
  /// o menu mostra apenas as opções de pastas.
  final bool showHiddenOption;

  /// Opção de esconder tarefas já concluídas (tela aberta).
  final bool showHideCompletedOption;
  final VoidCallback? onEditArea;

  Future<void> _handleSelected(BuildContext context, String action) async {
    switch (action) {
      case 'editArea':
        onEditArea?.call();
      case 'hidden':
        controller.toggleHidden();
      case 'hideCompleted':
        controller.toggleHideCompleted();
      case 'selectGroup':
        await _pickGroup(context);
      case 'newGroup':
        final newName = await _askName(context, title: 'Nova pasta');
        if (newName != null) controller.addGroup(newName);
      case 'renameGroup':
        final group = controller.selected;
        final renamed = await _askName(
          context,
          title: 'Renomear pasta',
          initial: group.name,
        );
        if (renamed != null) controller.renameGroup(group, renamed);
    }
  }

  Future<String?> _askName(
    BuildContext context, {
    required String title,
    String? initial,
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => _GroupNameDialog(title: title, initial: initial),
    );
  }

  Future<void> _pickGroup(BuildContext context) async {
    final pickedId = await showDialog<int>(
      context: context,
      builder: (_) => _GroupPickerDialog(controller: controller),
    );
    if (pickedId == null) return;

    final index = controller.groups.indexWhere((group) => group.id == pickedId);
    if (index != -1) controller.select(index);
  }

  @override
  Widget build(BuildContext context) {
    final hidden = controller.hidden;
    final menuStyle = GoogleFonts.poppins(
      fontSize: 14.5,
      color: Colors.black87,
    );

    return PopupMenuButton<String>(
      key: const Key('tasks-menu'),
      tooltip: 'Opções',
      padding: EdgeInsets.zero,
      icon: Icon(Icons.more_vert, color: color, size: size),
      color: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      onSelected: (action) => _handleSelected(context, action),
      itemBuilder: (context) => [
        if (showHideCompletedOption) ...[
          PopupMenuItem(
            value: 'hideCompleted',
            child: Row(
              children: [
                Icon(
                  controller.hideCompleted
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 20,
                  color: controller.hideCompleted
                      ? kSecondaryColor
                      : Colors.black54,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    controller.hideCompleted
                        ? 'Mostrar concluídos'
                        : 'Esconder concluídos',
                    style: menuStyle,
                  ),
                ),
                if (controller.hideCompleted)
                  const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: kSecondaryColor,
                  ),
              ],
            ),
          ),
          const PopupMenuDivider(),
        ],
        if (showHiddenOption) ...[
          PopupMenuItem(
            value: 'hidden',
            child: Row(
              children: [
                Icon(
                  hidden
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 20,
                  color: hidden ? kSecondaryColor : Colors.black54,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    hidden ? 'Mostrar tarefas' : 'Esconder tarefas',
                    style: menuStyle,
                  ),
                ),
                if (hidden)
                  const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: kSecondaryColor,
                  ),
              ],
            ),
          ),
          const PopupMenuDivider(),
        ],
        if (controller.groups.length > 1) ...[
          PopupMenuItem(
            value: 'selectGroup',
            child: Row(
              children: [
                const Icon(
                  Icons.folder_open_rounded,
                  size: 20,
                  color: Colors.black54,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text('Escolher pasta', style: menuStyle)),
                Text(
                  controller.selected.name,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.black38,
                  ),
                ),
              ],
            ),
          ),
        ],
        PopupMenuItem(
          value: 'newGroup',
          child: Row(
            children: [
              const Icon(
                Icons.create_new_folder_outlined,
                size: 20,
                color: Colors.black54,
              ),
              const SizedBox(width: 12),
              Text('Nova pasta', style: menuStyle),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'renameGroup',
          child: Row(
            children: [
              const Icon(
                Icons.drive_file_rename_outline_rounded,
                size: 20,
                color: Colors.black54,
              ),
              const SizedBox(width: 12),
              Text('Renomear pasta', style: menuStyle),
            ],
          ),
        ),
        if (onEditArea != null) ...[
          const PopupMenuDivider(),
          PopupMenuItem(
            key: const Key('edit-area-menu-item'),
            value: 'editArea',
            child: Row(
              children: [
                const Icon(
                  Icons.palette_outlined,
                  size: 20,
                  color: Colors.black54,
                ),
                const SizedBox(width: 12),
                Text('Editar área', style: menuStyle),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Diálogo de pastas: lista. Tocar seleciona a pasta; arrastar pelos
/// pontinhos reorganiza a ordem das pastas.
class _GroupPickerDialog extends StatefulWidget {
  const _GroupPickerDialog({required this.controller});

  final TaskController controller;

  @override
  State<_GroupPickerDialog> createState() => _GroupPickerDialogState();
}

class _GroupPickerDialogState extends State<_GroupPickerDialog> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final groups = controller.groups;
    final selected = controller.selected;

    return Dialog(
      key: const Key('group-picker-dialog'),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Escolher pasta',
                    style: GoogleFonts.poppins(
                      fontSize: 19,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arraste pelos pontinhos para reorganizar',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.black45,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ReorderableListView.builder(
                key: const Key('group-picker-list'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                padding: EdgeInsets.zero,
                itemCount: groups.length,
                onReorder: (oldIndex, newIndex) {
                  if (oldIndex < newIndex) newIndex -= 1;
                  controller.reorderGroup(oldIndex, newIndex);
                  setState(() {});
                },
                proxyDecorator: (child, index, animation) {
                  return AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) {
                      final t = Curves.easeOut.transform(animation.value);
                      return Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        elevation: 6 * t,
                        shadowColor: Colors.black26,
                        child: child,
                      );
                    },
                  );
                },
                itemBuilder: (context, index) {
                  final group = groups[index];
                  final isSelected = group.id == selected.id;

                  return _GroupListRow(
                    key: ValueKey('group-tile-${group.id}'),
                    index: index,
                    group: group,
                    selected: isSelected,
                    onTap: () => Navigator.of(context).pop(group.id),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }
}

class _GroupListRow extends StatelessWidget {
  const _GroupListRow({
    super.key,
    required this.index,
    required this.group,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final TaskGroup group;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('group-option-${group.id}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  group.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    color: Colors.black87,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              if (selected)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: kSecondaryColor,
                  ),
                ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    Icons.drag_indicator_rounded,
                    key: Key('group-drag-${group.id}'),
                    size: 20,
                    color: Colors.black26,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupNameDialog extends StatefulWidget {
  const _GroupNameDialog({required this.title, this.initial});

  final String title;
  final String? initial;

  @override
  State<_GroupNameDialog> createState() => _GroupNameDialogState();
}

class _GroupNameDialogState extends State<_GroupNameDialog> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _text.text.trim();
    if (name.isEmpty) return;

    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      title: Text(
        widget.title,
        style: GoogleFonts.poppins(
          fontSize: 19,
          color: Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
      content: TextField(
        key: const Key('group-name-field'),
        controller: _text,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        style: GoogleFonts.poppins(color: Colors.black87),
        decoration: InputDecoration(
          hintText: 'Nome da pasta',
          hintStyle: GoogleFonts.poppins(
            color: Colors.black38,
            fontSize: 15,
          ),
          filled: true,
          fillColor: const Color(0xFFFAF7F0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancelar',
            style: GoogleFonts.poppins(color: Colors.black45),
          ),
        ),
        TextButton(
          key: const Key('group-name-confirm'),
          onPressed: _submit,
          child: Text(
            'Salvar',
            style: GoogleFonts.poppins(
              color: kSecondaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
