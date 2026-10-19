import 'package:flutter/material.dart';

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
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: enabled ? onForgot : null,
              icon: const Icon(Icons.close_rounded),
              label: const Text('Bilemedim'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: enabled ? onRemembered : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Bildim'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
