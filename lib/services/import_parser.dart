import '../models/ticket.dart';

/// Jedan red iz uvezenog spiska (CSV / tekst).
class ImportRow {
  const ImportRow({
    required this.barcode,
    this.tier = '',
    this.holder = '',
    this.passType,
    this.maxScans,
    this.notes = '',
  });

  final String barcode;
  final String tier;
  final String holder;

  /// Ako je null, koristi se podrazumevana vrsta karte izabrana u formi.
  final PassType? passType;
  final int? maxScans;
  final String notes;
}

/// Rezultat čitanja spiska, sa brojkama za pregled pre uvoza.
class ImportPreview {
  const ImportPreview({
    required this.rows,
    required this.totalLines,
    required this.duplicates,
    required this.invalid,
  });

  final List<ImportRow> rows;
  final int totalLines;

  /// Kodovi koji se ponavljaju u spisku ili već postoje u bazi.
  final int duplicates;

  /// Prazni ili prekratki redovi.
  final int invalid;

  int get valid => rows.length;
}

/// Čita tekst sa jednim kodom po redu. Opcione kolone (odvojene sa ; , ili tab):
/// kod, kategorija, ime vlasnika, vrsta karte, broj ulazaka, napomena.
ImportPreview parseImport(String text, {Set<String> existing = const {}}) {
  final lines = text.split(RegExp(r'\r?\n'));
  final seen = <String>{};
  final rows = <ImportRow>[];
  var duplicates = 0;
  var invalid = 0;
  var headerHandled = false;

  const headerWords = {
    'barcode',
    'code',
    'ticket',
    'ticket_id',
    'id',
    'qr',
    'barcodes',
    'kod',
    'barkod',
  };

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) {
      // Prazni redovi na kraju teksta se ne broje kao greška.
      if (i < lines.length - 1) invalid++;
      continue;
    }

    List<String> parts = [line];
    if (line.contains('\t')) {
      parts = line.split('\t');
    } else if (line.contains(';')) {
      parts = line.split(';');
    } else if (line.contains(',')) {
      parts = line.split(',');
    }
    final clean = parts
        .map((p) => p.trim().replaceAll(RegExp('^["\']+|["\']+\$'), '').trim())
        .toList();
    final code = clean.first;

    if (!headerHandled &&
        rows.isEmpty &&
        headerWords.contains(code.toLowerCase())) {
      headerHandled = true;
      continue;
    }
    headerHandled = true;

    if (code.length < 2) {
      invalid++;
      continue;
    }
    if (seen.contains(code) || existing.contains(code)) {
      duplicates++;
      continue;
    }
    seen.add(code);

    String at(int index) => index < clean.length ? clean[index] : '';

    PassType? passType;
    final rawType = at(3).toLowerCase();
    if (const ['multipass', 'multi', 'unlimited'].contains(rawType)) {
      passType = PassType.multipass;
    } else if (const ['staff', 'staff_pass', 'crew'].contains(rawType)) {
      passType = PassType.staffPass;
    } else if (const ['limited_multi', 'limited', '2day', '3day']
        .contains(rawType)) {
      passType = PassType.limitedMulti;
    } else if (const ['single', 'jednokratna'].contains(rawType)) {
      passType = PassType.single;
    }

    final maxScans = int.tryParse(at(4));
    rows.add(ImportRow(
      barcode: code,
      tier: at(1),
      holder: at(2),
      passType: passType,
      maxScans: (maxScans != null && maxScans > 0) ? maxScans : null,
      notes: at(5),
    ));
  }

  return ImportPreview(
    rows: rows,
    totalLines: lines.where((l) => l.trim().isNotEmpty).length,
    duplicates: duplicates,
    invalid: invalid,
  );
}

/// Pravi probne barkodove (za isprobavanje aplikacije).
List<String> generateTestCodes(int count, String prefix) {
  final p = prefix.trim().isEmpty ? 'EV1' : prefix.trim();
  const tiers = ['REG', 'STD', 'GA'];
  return [
    for (var i = 1; i <= count; i++)
      '$p-${tiers[i % tiers.length]}-${(10000 + i).toString().padLeft(6, '0')}',
  ];
}
