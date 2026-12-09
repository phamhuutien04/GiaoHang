// ignore_for_file: deprecated_member_use, avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:html' as html;

import 'package:flutter/material.dart';

Widget vectorMapFallback({
  required String payload,
  required VoidCallback onReady,
  required VoidCallback onFailure,
}) =>
    _VectorMapFrame(payload: payload, onReady: onReady, onFailure: onFailure);

class _VectorMapFrame extends StatefulWidget {
  const _VectorMapFrame(
      {required this.payload, required this.onReady, required this.onFailure});

  final String payload;
  final VoidCallback onReady;
  final VoidCallback onFailure;

  @override
  State<_VectorMapFrame> createState() => _VectorMapFrameState();
}

class _VectorMapFrameState extends State<_VectorMapFrame> {
  html.MessagePort? _port;
  StreamSubscription<html.MessageEvent>? _messages;
  StreamSubscription<html.Event>? _loads;
  Timer? _deadline;

  void _connect(html.IFrameElement frame) {
    final target = frame.contentWindow;
    if (!mounted || target == null) return;
    _messages?.cancel();
    _port?.close();
    final channel = html.MessageChannel();
    _port = channel.port1;
    _messages = channel.port1.onMessage.listen((event) {
      if (!mounted || _port != channel.port1) return;
      if (event.data == 'shipmatch-vector-ready') {
        frame.style.pointerEvents = 'auto';
        _deadline?.cancel();
        widget.onReady();
      } else if (event.data == 'shipmatch-vector-failed') {
        _deadline?.cancel();
        widget.onFailure();
      }
    });
    // dart:html's onMessage stream automatically starts the MessagePort.
    // Only the embedded frame receives this port. Window identity is not
    // reliable across origins in dart:html's EventTarget wrapper.
    target.postMessage(widget.payload, '*', [channel.port2]);
  }

  void _attach(Object element) {
    final frame = element as html.IFrameElement;
    frame
      ..title = 'Bản đồ giao hàng'
      ..setAttribute('sandbox', 'allow-scripts')
      ..style.border = '0'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.pointerEvents = 'none';
    _loads = frame.onLoad.listen((_) => _connect(frame));
    _deadline = Timer(const Duration(seconds: 18), () {
      if (mounted) widget.onFailure();
    });
    frame.src = Uri.base.resolve('osm-vector-map.html?v=2').toString();
  }

  @override
  void didUpdateWidget(covariant _VectorMapFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.payload != widget.payload) {
      _port?.postMessage(widget.payload);
    }
  }

  @override
  void dispose() {
    _deadline?.cancel();
    _messages?.cancel();
    _loads?.cancel();
    _port?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      HtmlElementView.fromTagName(tagName: 'iframe', onElementCreated: _attach);
}
