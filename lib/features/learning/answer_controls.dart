import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class LearningAnswerControls extends StatelessWidget {
  const LearningAnswerControls({
    required this.enabled,
    required this.onRemembered,
    required this.onForgot,
    super.key,
  });

  final bool enabled;
  final VoidCallback onRemembered;
  final VoidCallback onForgot;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 5, 14, 8),
      child: Row(
        children: [
          Expanded(
            child: _AnswerChoice(
              enabled: enabled,
              title: 'Bilemedim',
              subtitle: 'Sola kaydır',
              icon: Icons.replay_rounded,
              color: AppTheme.error,
              onTap: onForgot,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _AnswerChoice(
              enabled: enabled,
              title: 'Bildim',
              subtitle: 'Sağa kaydır',
              icon: Icons.check_rounded,
              color: AppTheme.primary,
              onTap: onRemembered,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnswerChoice extends StatelessWidget {
  const _AnswerChoice({
    required this.enabled,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final bool enabled;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = color == AppTheme.error
        ? const Color(0xFFFCF4F0)
        : const Color(0xFFEEF4EF);
    final background =
        isDark ? Color.lerp(context.appSurface, color, .19)! : tint;
    return Opacity(
      opacity: enabled ? 1 : .55,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(19),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(19),
          child: Ink(
            height: 68,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: color.withValues(alpha: .42)),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: .10),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: color.withValues(alpha: .25)),
                    ),
                    child: Icon(icon, color: color, size: 19),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appOnSurface,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appOnSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
