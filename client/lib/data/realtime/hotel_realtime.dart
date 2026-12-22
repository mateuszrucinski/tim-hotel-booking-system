import 'dart:async';
import 'dart:convert';

import 'package:web_socket/web_socket.dart';

import 'hotel_event.dart';

/// Jedno połączenie na zalogowane konto. Ekrany współdzielą strumień zdarzeń.
class HotelRealtime {
  HotelRealtime(
    Uri apiBase,
    this._accessToken, {
    this._connect = WebSocket.connect,
    this._now = DateTime.now,
  }) : _uri = apiBase
           .resolve('ws')
           .replace(scheme: apiBase.scheme == 'https' ? 'wss' : 'ws');

  final Uri _uri;
  final Future<String?> Function({required bool forceRefresh}) _accessToken;
  final Future<WebSocket> Function(Uri) _connect;
  final DateTime Function() _now;
  late final _events = StreamController<HotelEvent>.broadcast(
    onListen: _authorize,
    onCancel: _stop,
  );
  Stream<HotelEvent> get events => _events.stream;

  WebSocket? _socket;
  StreamSubscription<WebSocketEvent>? _subscription;
  Timer? _timer;
  int _retrySeconds = 1;
  bool _authenticated = false;

  // Identyfikator chroni przed spóźnionymi odpowiedziami po wylogowaniu
  // lub przekroczeniu czasu na połączenie.
  int _attempt = 0;

  Future<void> _authorize({bool forceRefresh = false}) async {
    final attempt = ++_attempt;
    _timer = Timer(const Duration(seconds: 15), _lost);
    try {
      final token = await _accessToken(forceRefresh: forceRefresh);
      if (attempt != _attempt) return;
      if (token == null || token.isEmpty) {
        _lost(retry: false);
        return;
      }
      if (_socket != null) {
        _authenticate(token);
        return;
      }
      final socket = await _connect(_uri);
      if (attempt != _attempt) {
        unawaited(_closeSocket(socket));
        return;
      }
      _socket = socket;
      _subscription = socket.events.listen(
        _receive,
        onError: (Object _) => _lost(),
        onDone: _lost,
      );
      _authenticate(token);
    } catch (_) {
      if (attempt == _attempt) _lost(forceRefresh: forceRefresh);
    }
  }

  void _authenticate(String token) {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 10), _lost);
    _socket!.sendText(jsonEncode({'type': 'authenticate', 'token': token}));
  }

  void _receive(WebSocketEvent frame) {
    if (frame is CloseReceived) {
      _lost(
        retry: frame.code != 4403 && frame.code != 1007,
        forceRefresh: frame.code == 4401,
      );
      return;
    }
    if (frame is! TextDataReceived) return;
    final event = HotelEvent.parse(frame.text);
    if (event is LiveConnected) {
      final remaining = event.expiresAt.difference(_now());
      if (remaining <= Duration.zero) {
        _lost(forceRefresh: true);
        return;
      }
      _retrySeconds = 1;
      _timer?.cancel();
      // OIDC odnawia token, jeśli do wygaśnięcia pozostało mniej niż 30 s.
      final delay = remaining > const Duration(seconds: 40)
          ? remaining - const Duration(seconds: 20)
          : remaining ~/ 2;
      _timer = Timer(delay, _authorize);
      if (!_authenticated) _events.add(event);
      _authenticated = true;
    } else if (_authenticated && event != null) {
      _events.add(event);
    }
  }

  void _lost({bool retry = true, bool forceRefresh = false}) {
    _stop();
    _events.add(LiveDisconnected(retrying: retry));
    if (retry) {
      _timer = Timer(
        Duration(seconds: _retrySeconds),
        () => _authorize(forceRefresh: forceRefresh),
      );
      _retrySeconds = (_retrySeconds * 2).clamp(1, 30);
    }
  }

  void _stop() {
    _attempt++;
    _timer?.cancel();
    _authenticated = false;
    unawaited(_subscription?.cancel());
    _subscription = null;
    final socket = _socket;
    _socket = null;
    if (socket != null) unawaited(_closeSocket(socket));
  }

  Future<void> _closeSocket(WebSocket socket) async {
    try {
      await socket.close(1000);
    } on WebSocketException {
      // Druga strona mogła już zamknąć połączenie.
    }
  }

  void close() {
    _stop();
    unawaited(_events.close());
  }
}
