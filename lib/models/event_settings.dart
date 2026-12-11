import 'package:flutter/material.dart';

import 'enum_utils.dart';

/// Šta skeniranje radi sa kartom.
enum ServiceWorkflow { validateAndRecord, validateOnly, recordOnly }

extension ServiceWorkflowX on ServiceWorkflow {
  String get label => switch (this) {
        ServiceWorkflow.validateAndRecord => 'Provera i evidencija',
        ServiceWorkflow.validateOnly => 'Samo provera',
        ServiceWorkflow.recordOnly => 'Samo evidencija',
      };

  String get tag => switch (this) {
        ServiceWorkflow.validateAndRecord => 'PROVERA I EVIDENCIJA',
        ServiceWorkflow.validateOnly => 'SAMO PROVERA',
        ServiceWorkflow.recordOnly => 'SAMO EVIDENCIJA',
      };

  String get description => switch (this) {
        ServiceWorkflow.validateAndRecord =>
          'Standardna kontrola ulaza: proverava kartu u bazi, evidentira ulazak i pamti ko je skenirao.',
        ServiceWorkflow.validateOnly =>
          'Inspekcija: proverava kartu, ali je ne označava kao iskorišćenu.',
        ServiceWorkflow.recordOnly =>
          'Evidencija prisustva: beleži bilo koji barkod bez provere u bazi.',
      };

  IconData get icon => switch (this) {
        ServiceWorkflow.validateAndRecord => Icons.verified_user_outlined,
        ServiceWorkflow.validateOnly => Icons.search_rounded,
        ServiceWorkflow.recordOnly => Icons.edit_note_rounded,
      };
}

/// Način rada skenera.
enum ScanningMode { framing, wristbandPairing, batch, abCompare, kiosk }

extension ScanningModeX on ScanningMode {
  String get label => switch (this) {
        ScanningMode.framing => 'Pojedinačno',
        ScanningMode.wristbandPairing => 'Narukvice',
        ScanningMode.batch => 'Batch',
        ScanningMode.abCompare => 'A/B',
        ScanningMode.kiosk => 'Kiosk',
      };

  String get description => switch (this) {
        ScanningMode.framing => 'Jedno skeniranje, pa rezultat preko celog ekrana.',
        ScanningMode.wristbandPairing =>
          'Dva koraka: prvo karta, zatim narukvica koja se povezuje sa kartom.',
        ScanningMode.batch =>
          'Brzo skeniranje više kodova u red, pa provera svih odjednom.',
        ScanningMode.abCompare =>
          'Skenira se kod A pa kod B i proverava se da li se poklapaju.',
        ScanningMode.kiosk =>
          'Bez dodira: rezultat se sam zatvara i skener odmah nastavlja.',
      };

  IconData get icon => switch (this) {
        ScanningMode.framing => Icons.qr_code_scanner_rounded,
        ScanningMode.wristbandPairing => Icons.link_rounded,
        ScanningMode.batch => Icons.layers_outlined,
        ScanningMode.abCompare => Icons.compare_arrows_rounded,
        ScanningMode.kiosk => Icons.visibility_outlined,
      };
}

/// Zvuk i vibracija na skeneru (menja se jednim dodirom).
enum FeedbackMode { soundAndVibrate, vibrateOnly, muted }

extension FeedbackModeX on FeedbackMode {
  String get label => switch (this) {
        FeedbackMode.soundAndVibrate => 'Zvuk + vibracija',
        FeedbackMode.vibrateOnly => 'Samo vibracija',
        FeedbackMode.muted => 'Nečujno',
      };

  IconData get icon => switch (this) {
        FeedbackMode.soundAndVibrate => Icons.volume_up_rounded,
        FeedbackMode.vibrateOnly => Icons.vibration_rounded,
        FeedbackMode.muted => Icons.volume_off_rounded,
      };

  FeedbackMode get next => switch (this) {
        FeedbackMode.soundAndVibrate => FeedbackMode.vibrateOnly,
        FeedbackMode.vibrateOnly => FeedbackMode.muted,
        FeedbackMode.muted => FeedbackMode.soundAndVibrate,
      };
}

/// Podaci koje kontrolor unosi posle skeniranja (beleška, količina...).
class PostScanData {
  const PostScanData({
    this.note = '',
    this.quantity,
    this.checked = false,
    this.selectedOption = '',
  });

  final String note;
  final int? quantity;
  final bool checked;
  final String selectedOption;

  bool get isEmpty =>
      note.isEmpty && quantity == null && !checked && selectedOption.isEmpty;

  Map<String, dynamic> toJson() => {
        'note': note,
        'quantity': quantity,
        'checked': checked,
        'selectedOption': selectedOption,
      };

  factory PostScanData.fromJson(Map<String, dynamic> json) {
    return PostScanData(
      note: (json['note'] as String?) ?? '',
      quantity: json['quantity'] as int?,
      checked: (json['checked'] as bool?) ?? false,
      selectedOption: (json['selectedOption'] as String?) ?? '',
    );
  }
}

/// Pitanja koja se postavljaju kontroloru posle svakog skeniranja.
class PostScanPromptSettings {
  const PostScanPromptSettings({
    this.enabled = false,
    this.requireNote = false,
    this.noteLabel = 'Beleška',
    this.requireQuantity = false,
    this.quantityLabel = 'Količina',
    this.requireCheck = false,
    this.checkLabel = 'Narukvica stavljena',
    this.requireSelect = false,
    this.selectLabel = 'Zona',
    this.selectOptions = const ['Glavni ulaz', 'VIP', 'Mediji', 'Bekstejdž'],
  });

  final bool enabled;
  final bool requireNote;
  final String noteLabel;
  final bool requireQuantity;
  final String quantityLabel;
  final bool requireCheck;
  final String checkLabel;
  final bool requireSelect;
  final String selectLabel;
  final List<String> selectOptions;

  /// Da li treba prikazati formu posle skeniranja.
  bool get active =>
      enabled &&
      (requireNote || requireQuantity || requireCheck || requireSelect);

  PostScanPromptSettings copyWith({
    bool? enabled,
    bool? requireNote,
    String? noteLabel,
    bool? requireQuantity,
    String? quantityLabel,
    bool? requireCheck,
    String? checkLabel,
    bool? requireSelect,
    String? selectLabel,
    List<String>? selectOptions,
  }) {
    return PostScanPromptSettings(
      enabled: enabled ?? this.enabled,
      requireNote: requireNote ?? this.requireNote,
      noteLabel: noteLabel ?? this.noteLabel,
      requireQuantity: requireQuantity ?? this.requireQuantity,
      quantityLabel: quantityLabel ?? this.quantityLabel,
      requireCheck: requireCheck ?? this.requireCheck,
      checkLabel: checkLabel ?? this.checkLabel,
      requireSelect: requireSelect ?? this.requireSelect,
      selectLabel: selectLabel ?? this.selectLabel,
      selectOptions: selectOptions ?? this.selectOptions,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'requireNote': requireNote,
        'noteLabel': noteLabel,
        'requireQuantity': requireQuantity,
        'quantityLabel': quantityLabel,
        'requireCheck': requireCheck,
        'checkLabel': checkLabel,
        'requireSelect': requireSelect,
        'selectLabel': selectLabel,
        'selectOptions': selectOptions,
      };

  factory PostScanPromptSettings.fromJson(Map<String, dynamic> json) {
    const d = PostScanPromptSettings();
    final options = json['selectOptions'];
    return PostScanPromptSettings(
      enabled: (json['enabled'] as bool?) ?? d.enabled,
      requireNote: (json['requireNote'] as bool?) ?? d.requireNote,
      noteLabel: (json['noteLabel'] as String?) ?? d.noteLabel,
      requireQuantity: (json['requireQuantity'] as bool?) ?? d.requireQuantity,
      quantityLabel: (json['quantityLabel'] as String?) ?? d.quantityLabel,
      requireCheck: (json['requireCheck'] as bool?) ?? d.requireCheck,
      checkLabel: (json['checkLabel'] as String?) ?? d.checkLabel,
      requireSelect: (json['requireSelect'] as bool?) ?? d.requireSelect,
      selectLabel: (json['selectLabel'] as String?) ?? d.selectLabel,
      selectOptions: options is List
          ? options.map((e) => e.toString()).toList()
          : d.selectOptions,
    );
  }
}

/// Podešavanja jedne baze (događaja).
class EventSettings {
  const EventSettings({
    this.workflow = ServiceWorkflow.validateAndRecord,
    this.defaultMode = ScanningMode.framing,
    this.wristbandPairingEnabled = false,
    this.preventDuplicateWristbands = true,
    this.allowMultipleScans = false,
    this.resultScreenMs = 2000,
    this.autoAdvance = true,
    this.soundFeedback = true,
    this.vibrationFeedback = true,
    this.cooldownSeconds = 5,
    this.allowManualEntry = true,
    this.prompts = const PostScanPromptSettings(),
    this.smartPrefix = '',
    this.smartRegex = '',
    this.webhookUrl = '',
    this.webhookSecret = '',
    this.webhookEnabled = false,
  });

  final ServiceWorkflow workflow;
  final ScanningMode defaultMode;

  /// Dvokoračno uparivanje karte i narukvice.
  final bool wristbandPairingEnabled;
  final bool preventDuplicateWristbands;

  /// Dozvoljava ponovni ulaz sa jednokratnom kartom.
  final bool allowMultipleScans;

  /// Koliko dugo ostaje rezultat na ekranu (0 = dok se ne dodirne).
  final int resultScreenMs;
  final bool autoAdvance;
  final bool soundFeedback;
  final bool vibrationFeedback;

  /// Najkraći razmak između dva skeniranja iste karte (anti-passback).
  final int cooldownSeconds;
  final bool allowManualEntry;
  final PostScanPromptSettings prompts;

  /// Pametni filteri: prihvata samo kodove koji počinju prefiksom / prolaze regex.
  final String smartPrefix;
  final String smartRegex;

  final String webhookUrl;
  final String webhookSecret;
  final bool webhookEnabled;

  EventSettings copyWith({
    ServiceWorkflow? workflow,
    ScanningMode? defaultMode,
    bool? wristbandPairingEnabled,
    bool? preventDuplicateWristbands,
    bool? allowMultipleScans,
    int? resultScreenMs,
    bool? autoAdvance,
    bool? soundFeedback,
    bool? vibrationFeedback,
    int? cooldownSeconds,
    bool? allowManualEntry,
    PostScanPromptSettings? prompts,
    String? smartPrefix,
    String? smartRegex,
    String? webhookUrl,
    String? webhookSecret,
    bool? webhookEnabled,
  }) {
    return EventSettings(
      workflow: workflow ?? this.workflow,
      defaultMode: defaultMode ?? this.defaultMode,
      wristbandPairingEnabled:
          wristbandPairingEnabled ?? this.wristbandPairingEnabled,
      preventDuplicateWristbands:
          preventDuplicateWristbands ?? this.preventDuplicateWristbands,
      allowMultipleScans: allowMultipleScans ?? this.allowMultipleScans,
      resultScreenMs: resultScreenMs ?? this.resultScreenMs,
      autoAdvance: autoAdvance ?? this.autoAdvance,
      soundFeedback: soundFeedback ?? this.soundFeedback,
      vibrationFeedback: vibrationFeedback ?? this.vibrationFeedback,
      cooldownSeconds: cooldownSeconds ?? this.cooldownSeconds,
      allowManualEntry: allowManualEntry ?? this.allowManualEntry,
      prompts: prompts ?? this.prompts,
      smartPrefix: smartPrefix ?? this.smartPrefix,
      smartRegex: smartRegex ?? this.smartRegex,
      webhookUrl: webhookUrl ?? this.webhookUrl,
      webhookSecret: webhookSecret ?? this.webhookSecret,
      webhookEnabled: webhookEnabled ?? this.webhookEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'workflow': workflow.name,
        'defaultMode': defaultMode.name,
        'wristbandPairingEnabled': wristbandPairingEnabled,
        'preventDuplicateWristbands': preventDuplicateWristbands,
        'allowMultipleScans': allowMultipleScans,
        'resultScreenMs': resultScreenMs,
        'autoAdvance': autoAdvance,
        'soundFeedback': soundFeedback,
        'vibrationFeedback': vibrationFeedback,
        'cooldownSeconds': cooldownSeconds,
        'allowManualEntry': allowManualEntry,
        'prompts': prompts.toJson(),
        'smartPrefix': smartPrefix,
        'smartRegex': smartRegex,
        'webhookUrl': webhookUrl,
        'webhookSecret': webhookSecret,
        'webhookEnabled': webhookEnabled,
      };

  factory EventSettings.fromJson(Map<String, dynamic> json) {
    const d = EventSettings();
    final prompts = json['prompts'];
    return EventSettings(
      workflow: enumFromName(
          ServiceWorkflow.values, json['workflow'] as String?, d.workflow),
      defaultMode: enumFromName(
          ScanningMode.values, json['defaultMode'] as String?, d.defaultMode),
      wristbandPairingEnabled:
          (json['wristbandPairingEnabled'] as bool?) ?? d.wristbandPairingEnabled,
      preventDuplicateWristbands: (json['preventDuplicateWristbands'] as bool?) ??
          d.preventDuplicateWristbands,
      allowMultipleScans:
          (json['allowMultipleScans'] as bool?) ?? d.allowMultipleScans,
      resultScreenMs: (json['resultScreenMs'] as int?) ?? d.resultScreenMs,
      autoAdvance: (json['autoAdvance'] as bool?) ?? d.autoAdvance,
      soundFeedback: (json['soundFeedback'] as bool?) ?? d.soundFeedback,
      vibrationFeedback:
          (json['vibrationFeedback'] as bool?) ?? d.vibrationFeedback,
      cooldownSeconds: (json['cooldownSeconds'] as int?) ?? d.cooldownSeconds,
      allowManualEntry: (json['allowManualEntry'] as bool?) ?? d.allowManualEntry,
      prompts: prompts is Map<String, dynamic>
          ? PostScanPromptSettings.fromJson(prompts)
          : d.prompts,
      smartPrefix: (json['smartPrefix'] as String?) ?? d.smartPrefix,
      smartRegex: (json['smartRegex'] as String?) ?? d.smartRegex,
      webhookUrl: (json['webhookUrl'] as String?) ?? d.webhookUrl,
      webhookSecret: (json['webhookSecret'] as String?) ?? d.webhookSecret,
      webhookEnabled: (json['webhookEnabled'] as bool?) ?? d.webhookEnabled,
    );
  }
}
