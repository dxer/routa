import 'package:material_ui/material_ui.dart';

import '../../core/models/routing.dart';
import '../theme/routa_theme.dart';

/// Material Symbols replacement for legacy scene emoji.
IconData sceneIconFor(SceneCard scene) {
  switch (scene.id) {
    case 'ai':
      return Icons.auto_awesome_rounded;
    case 'dev':
      return Icons.code_rounded;
    case 'streaming':
      return Icons.play_circle_outline_rounded;
    case 'cn-lan':
      return Icons.home_outlined;
    case 'ads':
      return Icons.shield_outlined;
  }
  return sceneIconForEmoji(scene.emoji);
}

IconData sceneIconForEmoji(String emoji) {
  switch (emoji) {
    case '🤖':
      return Icons.auto_awesome_rounded;
    case '💻':
      return Icons.code_rounded;
    case '🎬':
    case '📺':
      return Icons.play_circle_outline_rounded;
    case '🏠':
      return Icons.home_outlined;
    case '🛡️':
      return Icons.shield_outlined;
    case '🎮':
      return Icons.sports_esports_outlined;
    case '🎵':
      return Icons.music_note_rounded;
    case '☁️':
      return Icons.cloud_outlined;
    case '💬':
      return Icons.chat_bubble_outline_rounded;
    case '🛒':
      return Icons.shopping_bag_outlined;
    case '🏢':
      return Icons.business_outlined;
    case '📚':
      return Icons.menu_book_outlined;
    case '🔒':
      return Icons.lock_outline_rounded;
    default:
      return Icons.widgets_rounded;
  }
}

Color sceneTintFor(BuildContext context, SceneCard scene) {
  final p = context.palette;
  switch (scene.id) {
    case 'ai':
      return p.accent;
    case 'dev':
      return const Color(0xFF4285F4);
    case 'streaming':
      return const Color(0xFFEA8600);
    case 'cn-lan':
      return p.success;
    case 'ads':
      return p.warning;
  }
  return p.accent;
}

class SceneIcon extends StatelessWidget {
  const SceneIcon({super.key, required this.scene, this.size = 40});
  final SceneCard scene;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = sceneTintFor(context, scene);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.palette.isDark ? 0.20 : 0.12),
        shape: BoxShape.circle,
      ),
      child: Icon(sceneIconFor(scene), size: size * 0.52, color: color),
    );
  }
}
