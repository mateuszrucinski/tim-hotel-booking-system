import 'dart:async';

import 'package:flutter/widgets.dart';

import '../data/realtime/hotel_event.dart';

/// Subskrypcja jest aktywna tylko wtedy, gdy ekran ma źródło zdarzeń.
abstract class LiveState<T extends StatefulWidget> extends State<T> {
  Stream<HotelEvent>? get updates;
  void onHotelEvent(HotelEvent event);

  Stream<HotelEvent>? _source;
  StreamSubscription<HotelEvent>? _subscription;

  void _subscribe() {
    if (_source == updates) return;
    unawaited(_subscription?.cancel());
    _source = updates;
    _subscription = _source?.listen(onHotelEvent);
  }

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _subscribe();
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
