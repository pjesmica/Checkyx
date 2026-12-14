import 'package:checkyx/models/ticket.dart';
import 'package:checkyx/services/csv_file_reader.dart';
import 'package:checkyx/services/import_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('obican spisak, jedan kod po redu', () {
    final p = parseImport('AAA-1\nAAA-2\nAAA-1\n');
    expect(p.rows.map((r) => r.barcode), ['AAA-1', 'AAA-2']);
    expect(p.duplicates, 1);
  });

  test('CSV sa zaglavljem u drugom redosledu i navodnicima', () {
    const csv = 'ime,barkod,napomena,vrsta\n'
        '"Petrović, Ana",T-001,"rekla je ""VIP""",multipass\n'
        'Marko,T-002,,staff\n';
    final p = parseImport(csv);
    expect(p.rows.length, 2);
    expect(p.rows[0].barcode, 'T-001');
    expect(p.rows[0].holder, 'Petrović, Ana');
    expect(p.rows[0].notes, 'rekla je "VIP"');
    expect(p.rows[0].passType, PassType.multipass);
    expect(p.rows[1].passType, PassType.staffPass);
  });

  test('izvezen CSV iz aplikacije se ponovo uvozi', () {
    const csv =
        'barkod,kategorija,ime,vrsta,broj_ulazaka,status,skenirano,vreme,skenirao,narukvica,napomena\n'
        'X-1,VIP,Ana,limited,3,Neiskorišćena,0,,,,"napomena; sa tačka-zarezom"\n';
    final p = parseImport(csv);
    expect(p.rows.single.tier, 'VIP');
    expect(p.rows.single.maxScans, 3);
    expect(p.rows.single.passType, PassType.limitedMulti);
    expect(p.rows.single.notes, 'napomena; sa tačka-zarezom');
  });

  test('postojeci kodovi se ne racunaju (bez obzira na velika slova)', () {
    final p = parseImport('abc-1\nABC-2', existing: {'ABC-1'});
    expect(p.rows.single.barcode, 'ABC-2');
    expect(p.duplicates, 1);
  });

  test('fajl + nalepljen tekst zajedno', () {
    final p = parseImportSources(['kod\nA-1\nA-2', 'A-2\nA-3']);
    expect(p.rows.map((r) => r.barcode), ['A-1', 'A-2', 'A-3']);
    expect(p.duplicates, 1);
  });

  test('BOM i Latin-1 dekodiranje', () {
    expect(decodeCsvBytes([0xEF, 0xBB, 0xBF, 0x41, 0x2C]), 'A,');
    expect(decodeCsvBytes([0x41, 0xE9]), 'Aé');
  });
}
