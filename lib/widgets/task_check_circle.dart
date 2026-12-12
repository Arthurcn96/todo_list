import 'package:flutter/material.dart';
import 'package:todo_list/constants.dart';

class TaskCheckCircle extends StatelessWidget {
  const TaskCheckCircle({
    super.key,
    required this.done,
    this.size = 22,
    this.color,
  });

  final bool done;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? kSecondaryColor;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? effectiveColor : Colors.transparent,
        border: Border.all(
          color: done ? Colors.transparent : Colors.black26,
          width: 1.5,
        ),
      ),
      child: done
          ? Icon(
              Icons.check_rounded,
              size: size * 0.62,
              color: Colors.white,
            )
          : null,
    );
  }
}
