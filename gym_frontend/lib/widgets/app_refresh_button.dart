import 'package:flutter/material.dart';

/// Bouton d'actualisation standard (AppBar ou en-tête d'onglet).
class AppRefreshButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Color? color;
  final double iconSize;

  const AppRefreshButton({
    super.key,
    required this.onPressed,
    this.color,
    this.iconSize = 22,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(
        Icons.refresh_rounded,
        color: color ?? const Color(0xFF6B7A99),
        size: iconSize,
      ),
      tooltip: 'Actualiser',
      onPressed: onPressed,
    );
  }
}
