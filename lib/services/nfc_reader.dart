import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';
import 'package:nfc_manager/ndef_record.dart';

/// Čita NFC kartice i vraća njihov kod kao tekst, isto kao barkod.
///
/// Kod karte je:
/// 1. tekst upisan na karticu (NDEF tekstualni zapis), ako postoji;
/// 2. inače serijski broj kartice (UID) kao heks, npr. `04A23B1C5D6E80`.
class NfcReader {
  NfcReader._();

  static bool get _supportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Da li uređaj ima NFC i da li je uključen.
  static Future<bool> isAvailable() async {
    if (!_supportedPlatform) return false;
    try {
      final a = await NfcManager.instance.checkAvailability();
      return a == NfcAvailability.enabled;
    } catch (_) {
      return false;
    }
  }

  /// Počinje osluškivanje. [onCode] se poziva za svaku prislonjenu karticu,
  /// a sesija ostaje otvorena dok se ne pozove [stop].
  static Future<void> start({
    required void Function(String code) onCode,
    void Function(String message)? onError,
  }) async {
    if (!_supportedPlatform) return;
    await NfcManager.instance.startSession(
      pollingOptions: const {
        NfcPollingOption.iso14443,
        NfcPollingOption.iso15693,
      },
      alertMessageIos: 'Prislonite NFC karticu uz telefon',
      // Na iOS-u posle svake kartice automatski nastavlja da traži sledeću.
      invalidateAfterFirstReadIos: false,
      onSessionErrorIos: (e) => onError?.call(e.message),
      onDiscovered: (tag) {
        final code = codeOf(tag);
        if (code == null || code.isEmpty) {
          onError?.call('Kartica nije prepoznata. Pokušajte ponovo.');
          return;
        }
        onCode(code);
      },
    );
  }

  static Future<void> stop() async {
    if (!_supportedPlatform) return;
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {}
  }

  /// Izvlači kod iz kartice: prvo NDEF tekst, pa UID.
  static String? codeOf(NfcTag tag) {
    final text = _ndefText(tag);
    if (text != null && text.trim().isNotEmpty) return text.trim();
    final id = _identifier(tag);
    if (id == null || id.isEmpty) return null;
    return id
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join()
        .toUpperCase();
  }

  static String? _ndefText(NfcTag tag) {
    final message = defaultTargetPlatform == TargetPlatform.android
        ? NdefAndroid.from(tag)?.cachedNdefMessage
        : NdefIos.from(tag)?.cachedNdefMessage;
    final records = message?.records;
    if (records == null) return null;
    for (final r in records) {
      final isText = r.typeNameFormat == TypeNameFormat.wellKnown &&
          r.type.length == 1 &&
          r.type.first == 0x54; // 'T'
      if (!isText || r.payload.isEmpty) continue;
      final status = r.payload.first;
      final start = 1 + (status & 0x3F); // preskače oznaku jezika
      if (start > r.payload.length) continue;
      final bytes = r.payload.sublist(start);
      final utf16 = (status & 0x80) != 0;
      if (utf16) {
        final units = <int>[
          for (var i = 0; i + 1 < bytes.length; i += 2)
            (bytes[i] << 8) | bytes[i + 1],
        ];
        return String.fromCharCodes(units);
      }
      return utf8.decode(bytes, allowMalformed: true);
    }
    return null;
  }

  static Uint8List? _identifier(NfcTag tag) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      return NfcTagAndroid.from(tag)?.id;
    }
    return MiFareIos.from(tag)?.identifier ??
        Iso7816Ios.from(tag)?.identifier ??
        Iso15693Ios.from(tag)?.identifier ??
        FeliCaIos.from(tag)?.currentIDm;
  }
}
