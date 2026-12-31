import 'package:flutter/material.dart';

/// Blinking red dot shown while a live class is inside its scheduled time.
class LiveNowDot extends StatefulWidget {
  const LiveNowDot({super.key, this.size = 8});

  final double size;

  @override
  State<LiveNowDot> createState() => _LiveNowDotState();
}

class _LiveNowDotState extends State<LiveNowDot> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.25, end: 1).animate(_controller),
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
      ),
    );
  }
}

class LiveNowBadge extends StatelessWidget {
  const LiveNowBadge({super.key, this.label = 'LIVE'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LiveNowDot(),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700, fontSize: 12)),
        ],
      ),
    );
  }
}
