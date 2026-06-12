import 'dart:async';
import 'package:flutter/material.dart';

/// Intervalle de rafraîchissement « quasi temps réel » pour la messagerie.
const Duration kLiveMessagePollInterval = Duration(seconds: 30);

/// Lance un timer qui appelle [onTick] tant que le widget est monté.
Timer startLivePoll(void Function() onTick, {Duration? interval}) {
  return Timer.periodic(interval ?? kLiveMessagePollInterval, (_) => onTick());
}

/// Invalide des providers Riverpod à intervalle régulier (badges, listes).
class LiveProviderPoller extends StatefulWidget {
  final Widget child;
  final Duration interval;
  final void Function() onTick;

  const LiveProviderPoller({
    super.key,
    required this.child,
    required this.onTick,
    this.interval = const Duration(seconds: 30),
  });

  @override
  State<LiveProviderPoller> createState() => _LiveProviderPollerState();
}

class _LiveProviderPollerState extends State<LiveProviderPoller> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (mounted) widget.onTick();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
