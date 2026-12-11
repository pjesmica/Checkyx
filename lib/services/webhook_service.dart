import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/event_settings.dart';
import '../models/scan_log.dart';

/// Šalje obaveštenje na spoljašnji sistem (webhook) posle svakog skeniranja.
class WebhookService {
  /// Šalje skeniranje u pozadini. Greške se ignorišu (skener ne sme da čeka).
  static void dispatch(EventSettings settings, ScanLog log) {
    if (!settings.webhookEnabled || settings.webhookUrl.trim().isEmpty) return;
    final uri = Uri.tryParse(settings.webhookUrl.trim());
    if (uri == null || !uri.hasScheme) return;

    unawaited(_post(uri, settings.webhookSecret, {
      'event': 'scan.processed',
      'timestamp': log.scannedAt.toIso8601String(),
      'scan': log.toJson(),
    }).catchError((Object _) => false));
  }

  /// Proba veze: vraća poruku za korisnika.
  static Future<String> test(String url, String secret) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'Unesite ispravnu adresu (npr. https://vas-sajt.com/webhook).';
    }
    try {
      final ok = await _post(uri, secret, {
        'event': 'webhook.test',
        'timestamp': DateTime.now().toIso8601String(),
      });
      return ok
          ? 'Uspešno: server je primio probnu poruku.'
          : 'Server je odgovorio greškom. Proverite adresu.';
    } catch (_) {
      return 'Slanje nije uspelo. Proverite internet vezu i adresu.';
    }
  }

  static Future<bool> _post(
    Uri uri,
    String secret,
    Map<String, dynamic> body,
  ) async {
    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'X-Checkyx-Secret': secret,
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    return response.statusCode >= 200 && response.statusCode < 300;
  }
}
