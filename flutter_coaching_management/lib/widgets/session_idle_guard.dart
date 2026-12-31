import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api.dart';
import '../session.dart';
import '../session_activity.dart';

/// Keeps the signed-in session alive across refresh, and logs out after 15 idle minutes.
class SessionIdleGuard extends ConsumerStatefulWidget {
  const SessionIdleGuard({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<SessionIdleGuard> createState() => _SessionIdleGuardState();
}

class _SessionIdleGuardState extends ConsumerState<SessionIdleGuard> with WidgetsBindingObserver {
  Timer? _clock;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
    _clock = Timer.periodic(const Duration(seconds: 20), (_) => _checkIdle());
  }

  @override
  void dispose() {
    _clock?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    _touch();
    return false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkIdle();
    } else if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      ref.read(sessionProvider).persistActivity(force: true);
    }
  }

  void _touch() {
    final session = ref.read(sessionProvider);
    if (!session.signedIn) return;
    session.touchActivity();
  }

  Future<void> _checkIdle() async {
    final session = ref.read(sessionProvider);
    if (!session.signedIn || _loggingOut) return;
    if (VideoPlayback.isPlaying) {
      await session.touchActivity();
      return;
    }
    if (!session.idleExpired) return;
    _loggingOut = true;
    try {
      await ref.read(apiProvider).logout();
    } finally {
      _loggingOut = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _touch(),
      onPointerSignal: (_) => _touch(),
      onPointerHover: (_) => _touch(),
      child: widget.child,
    );
  }
}
