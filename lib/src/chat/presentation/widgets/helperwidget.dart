// ─── Helper widgets ───────────────────────────────────────

import 'package:flutter/material.dart';

class PulsingDot extends StatefulWidget {
  final Color color;
  const PulsingDot({required this.color});

  @override
  State<PulsingDot> createState() => _PulsingDotState();
}

class _PulsingDotState extends State<PulsingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _ctrl,
        child: Container(
          width: 10,
          height: 10,
          decoration:
              BoxDecoration(color: widget.color, shape: BoxShape.circle),
        ),
      );
}

class WaveformPlaceholder extends StatefulWidget {
  final Color color;
  const WaveformPlaceholder({required this.color});

  @override
  State<WaveformPlaceholder> createState() => WaveformPlaceholderState();
}

class WaveformPlaceholderState extends State<WaveformPlaceholder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: List.generate(12, (i) {
            final phase = (i / 12 + _ctrl.value) % 1.0;
            final h = 4.0 + 16.0 * (0.5 - (phase - 0.5).abs()) * 2;
            return Container(
              width: 3,
              height: h.clamp(4.0, 20.0),
              decoration: BoxDecoration(
                color: widget.color.withOpacity(0.7),
                borderRadius: BorderRadius.circular(2),
              ),
            );
          }),
        ),
      );
}
