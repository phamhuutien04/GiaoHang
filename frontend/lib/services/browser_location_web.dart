// ignore: deprecated_member_use
import 'dart:html' as html;

Future<Map<String, double>> getCurrentBrowserLocation() async {
  final position = await html.window.navigator.geolocation.getCurrentPosition(
    enableHighAccuracy: true,
    timeout: const Duration(seconds: 12),
  );
  return {
    'latitude': position.coords!.latitude!.toDouble(),
    'longitude': position.coords!.longitude!.toDouble(),
    'accuracy': position.coords!.accuracy!.toDouble(),
  };
}
