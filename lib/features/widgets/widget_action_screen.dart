import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/daily_word_widget_service.dart';

class WidgetActionScreen extends StatefulWidget {
  const WidgetActionScreen({
    super.key,
    this.toggleRecall = false,
    this.surpriseAction,
  });

  final bool toggleRecall;
  final String? surpriseAction;

  @override
  State<WidgetActionScreen> createState() => _WidgetActionScreenState();
}

class _WidgetActionScreenState extends State<WidgetActionScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (widget.surpriseAction == 'reveal') {
          await DailyWordWidgetService.revealSurprise();
        } else if (widget.toggleRecall) {
          await DailyWordWidgetService.toggleRecallAnswer();
        } else {
          await DailyWordWidgetService.nextWord();
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kelime ilerlemesi kaydedilemedi.')),
          );
        }
      }
      if (mounted) context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}
