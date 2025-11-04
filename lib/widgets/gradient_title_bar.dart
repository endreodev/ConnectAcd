import 'package:flutter/material.dart';

/// A Mac-like title bar with left-side traffic lights and gradient background.
class GradientTitleBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final List<Widget>? actions;
  final double height;
  final Color start;
  final Color end;

  const GradientTitleBar({
    super.key,
    this.title,
    this.actions,
    this.height = 48,
    this.start = const Color(0xFF000000),
    this.end = const Color(0xFF279B37),
  });

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [start, end],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      padding: const EdgeInsets.only(left: 12, right: 8),
      child: Row(
        children: [
          // Mac-like traffic lights
          _Dot(color: const Color(0xFFff5f57)),
          const SizedBox(width: 6),
          _Dot(color: const Color(0xFFfebc2e)),
          const SizedBox(width: 6),
          _Dot(color: const Color(0xFF28c840)),
          const SizedBox(width: 12),
          // Title centered-ish
          Expanded(
            child: DefaultTextStyle(
              style: theme.textTheme.titleMedium!.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
              child: Align(
                alignment: Alignment.centerLeft,
                child: title ?? const SizedBox.shrink(),
              ),
            ),
          ),
          if (actions != null) ...[Row(children: actions!)],
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;
  const _Dot({required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
    );
  }
}
