import 'dart:convert';

import 'package:file_picker/file_picker.dart';

/// Najveći fajl koji se učitava (5 MB je dovoljno za stotine hiljada kodova).
const _maxBytes = 5 * 1024 * 1024;

/// Rezultat biranja fajla: tekst ili poruka o grešci.
class PickedCsv {
  const PickedCsv({required this.name, this.text, this.error});

  final String name;
  final String? text;
  final String? error;
}

/// Otvara izbor fajla (.csv / .txt) i vraća njegov sadržaj kao tekst.
/// Vraća null ako je korisnik odustao.
Future<PickedCsv?> pickCsvFile() async {
  final PlatformFile? file;
  try {
    file = await FilePicker.pickFile(
      dialogTitle: 'Izaberite CSV sa kodovima',
      type: FileType.custom,
      allowedExtensions: const ['csv', 'txt'],
    );
  } catch (e) {
    return PickedCsv(name: '', error: 'Fajl nije moguće otvoriti ($e).');
  }
  if (file == null) return null;

  try {
    final size = await file.length();
    if (size != null && size > _maxBytes) {
      return PickedCsv(name: file.name, error: 'Fajl je prevelik (max 5 MB).');
    }
    final bytes = await file.readAsBytes();
    return PickedCsv(name: file.name, text: decodeCsvBytes(bytes));
  } catch (e) {
    return PickedCsv(name: file.name, error: 'Fajl nije moguće pročitati.');
  }
}

/// Pretvara bajtove u tekst: UTF-8 (sa ili bez BOM-a), a ako nije važeći
/// UTF-8 (npr. stariji Excel izvoz), čita se kao Latin-1.
String decodeCsvBytes(List<int> bytes) {
  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    text = latin1.decode(bytes);
  }
  if (text.startsWith('﻿')) text = text.substring(1);
  return text;
}
