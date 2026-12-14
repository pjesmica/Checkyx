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

/// Nazivi kolona u zaglavlju CSV-a (mala slova) za svako polje.
const _barcodeHeaders = {
  'barcode',
  'barcodes',
  'code',
  'ticket',
  'ticket_id',
  'id',
  'qr',
  'kod',
  'barkod',
};
const _tierHeaders = {'kategorija', 'category', 'tier'};
const _holderHeaders = {
  'ime',
  'name',
  'holder',
  'vlasnik',
  'ime_vlasnika',
  'holder_name',
};
const _typeHeaders = {'vrsta', 'type', 'pass_type', 'tip'};
const _maxHeaders = {'broj_ulazaka', 'max_scans', 'max', 'ulazaka'};
const _notesHeaders = {'napomena', 'notes', 'note'};

/// Deli jedan red na kolone. Delimiter je tab, ; ili , (tim redom, prvi koji
/// se pojavi van navodnika). Polja pod navodnicima mogu sadržati delimiter,
/// a "" unutar navodnika je jedan navodnik.
List<String> splitCsvLine(String line) {
  String? delimiter;
  var quoted = false;
  final found = <String>{};
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (c == '"') {
      quoted = !quoted;
    } else if (!quoted && (c == '\t' || c == ';' || c == ',')) {
      found.add(c);
    }
  }
  for (final d in const ['\t', ';', ',']) {
    if (found.contains(d)) {
      delimiter = d;
      break;
    }
  }

  final cells = <String>[];
  final cell = StringBuffer();
  quoted = false;
  for (var i = 0; i < line.length; i++) {
    final c = line[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < line.length && line[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(c);
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == delimiter) {
      cells.add(cell.toString());
      cell.clear();
    } else {
      cell.write(c);
    }
  }
  cells.add(cell.toString());
  return cells
      .map((p) => p.trim().replaceAll(RegExp("^'+|'+\$"), '').trim())
      .toList();
}

/// Čita tekst sa jednim kodom po redu (zalepljen spisak ili .csv fajl).
/// Opcione kolone (odvojene sa ; , ili tab):
/// kod, kategorija, ime vlasnika, vrsta karte, broj ulazaka, napomena.
/// Ako prvi red ima zaglavlje (npr. barkod,ime,...), kolone se prepoznaju po
/// nazivu, pa redosled nije bitan i višak kolona se zanemaruje.
ImportPreview parseImport(String text, {Set<String> existing = const {}}) {
  final lines = text.split(RegExp(r'\r?\n'));
  final known = {for (final e in existing) e.toLowerCase()};
  final seen = <String>{};
  final rows = <ImportRow>[];
  var duplicates = 0;
  var invalid = 0;
  var firstLine = true;

  // Podrazumevani raspored kolona (bez zaglavlja).
  var colCode = 0, colTier = 1, colHolder = 2, colType = 3;
  var colMax = 4, colNotes = 5;

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty) {
      // Prazni redovi na kraju teksta se ne broje kao greška.
      if (i < lines.length - 1) invalid++;
      continue;
    }

    final clean = splitCsvLine(line);

    if (firstLine) {
      firstLine = false;
      final names = clean.map((c) => c.toLowerCase()).toList();
      final codeIndex = names.indexWhere(_barcodeHeaders.contains);
      if (codeIndex >= 0) {
        int find(Set<String> keys) => names.indexWhere(keys.contains);
        colCode = codeIndex;
        colTier = find(_tierHeaders);
        colHolder = find(_holderHeaders);
        colType = find(_typeHeaders);
        colMax = find(_maxHeaders);
        colNotes = find(_notesHeaders);
        continue;
      }
    }

    String at(int index) =>
        (index >= 0 && index < clean.length) ? clean[index] : '';

    final code = at(colCode);
    if (code.length < 2) {
      invalid++;
      continue;
    }
    final key = code.toLowerCase();
    if (seen.contains(key) || known.contains(key)) {
      duplicates++;
      continue;
    }
    seen.add(key);

    PassType? passType;
    final rawType = at(colType).toLowerCase();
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

    final maxScans = int.tryParse(at(colMax));
    rows.add(ImportRow(
      barcode: code,
      tier: at(colTier),
      holder: at(colHolder),
      passType: passType,
      maxScans: (maxScans != null && maxScans > 0) ? maxScans : null,
      notes: at(colNotes),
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

/// Čita više izvora (npr. učitan .csv fajl i ručno nalepljen tekst) kao jedan
/// spisak. Svaki izvor ima svoje zaglavlje; duplikati se traže kroz sve.
ImportPreview parseImportSources(
  List<String> texts, {
  Set<String> existing = const {},
}) {
  final known = {...existing};
  final rows = <ImportRow>[];
  var total = 0, duplicates = 0, invalid = 0;
  for (final text in texts) {
    if (text.trim().isEmpty) continue;
    final p = parseImport(text, existing: known);
    rows.addAll(p.rows);
    known.addAll(p.rows.map((r) => r.barcode));
    total += p.totalLines;
    duplicates += p.duplicates;
    invalid += p.invalid;
  }
  return ImportPreview(
    rows: rows,
    totalLines: total,
    duplicates: duplicates,
    invalid: invalid,
  );
}
