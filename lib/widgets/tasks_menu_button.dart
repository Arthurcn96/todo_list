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
    this.onEditArea,
  });

  final TaskController controller;
  final Color color;
  final double size;

  /// O esconder vale só para o card da tela principal; na tela aberta
  /// o menu mostra apenas as opções de pastas.
  final bool showHiddenOption;
  final VoidCallback? onEditArea;

  Future<void> _handleSelected(BuildContext context, String action) async {
    switch (action) {
      case 'editArea':
        onEditArea?.call();
      case 'hidden':
        controller.toggleHidden();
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
    final groups = controller.groups;
    final picked = await showDialog<TaskGroup>(
      context: context,
      builder: (_) => _GroupPickerDialog(
        groups: groups,
        selected: controller.selected,
      ),
    );
    if (picked == null) return;

    final index = groups.indexWhere((group) => group.id == picked.id);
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

class _GroupPickerDialog extends StatelessWidget {
  const _GroupPickerDialog({required this.groups, required this.selected});

  final List<TaskGroup> groups;
  final TaskGroup selected;

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      title: Text(
        'Escolher pasta',
        style: GoogleFonts.poppins(
          fontSize: 19,
          color: Colors.black87,
          fontWeight: FontWeight.w600,
        ),
      ),
      children: [
        for (final group in groups)
          SimpleDialogOption(
            key: Key('group-option-${group.id}'),
            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 12,
            ),
            onPressed: () => Navigator.of(context).pop(group),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.name,
                    style: GoogleFonts.poppins(
                      fontSize: 15.5,
                      color: Colors.black87,
                    ),
                  ),
                ),
                if (group.id == selected.id)
                  const Icon(
                    Icons.check_rounded,
                    size: 20,
                    color: kSecondaryColor,
                  ),
              ],
            ),
          ),
      ],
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
