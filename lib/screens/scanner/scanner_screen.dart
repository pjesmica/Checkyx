import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../../consts/app_colors.dart';
import '../../models/event_db.dart';
import '../../models/event_settings.dart';
import '../../models/scan_log.dart';
import '../../models/ticket.dart';
import '../../models/validation_outcome.dart';
import '../../providers/auth_provider.dart';
import '../../providers/events_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/nfc_reader.dart';
import '../../services/scan_feedback.dart';
import '../../services/webhook_service.dart';
import 'result_overlay.dart';
import 'scanner_sheets.dart';

/// Skener ulaza. Rezultat se prikazuje preko celog ekrana.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.dbId,
    this.returnAfterScan = false,
  });

  final String dbId;

  /// Kad je uključeno, kamera se gasi čim se karta očita, a posle rezultata
  /// skener se zatvara i vraća na početni ekran baze.
  final bool returnAfterScan;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final MobileScannerController _camera = MobileScannerController(
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.normal,
  );

  late ScanningMode _mode;
  bool _torch = false;
  bool _busy = false;
  ValidationOutcome? _outcome;
  Timer? _autoTimer;

  String? _lastCode;
  DateTime _lastAt = DateTime.fromMillisecondsSinceEpoch(0);

  // Stanja za višekoračne režime.
  Ticket? _pairTicket;
  String? _compareA;
  final List<String> _batch = [];

  // NFC: null = još proveravamo, false = uređaj nema NFC ili je isključen.
  bool? _nfcAvailable;
  String? _nfcError;

  bool get _isNfc => _mode == ScanningMode.nfc;

  @override
  void initState() {
    super.initState();
    final e = context.read<EventsProvider>().eventById(widget.dbId);
    _mode = _modeFor(e);
    if (_isNfc) _startNfc();
  }

  Future<void> _startNfc() async {
    final ok = await NfcReader.isAvailable();
    if (!mounted || !_isNfc) return;
    setState(() {
      _nfcAvailable = ok;
      _nfcError = null;
    });
    if (!ok) return;
    try {
      await NfcReader.start(
        onCode: (code) {
          if (mounted) _accept(code);
        },
        onError: (msg) {
          if (mounted) setState(() => _nfcError = msg);
        },
      );
    } catch (e) {
      if (mounted) setState(() => _nfcError = 'NFC nije moguće pokrenuti.');
    }
  }

  /// Režim skeniranja postavlja isključivo admin u podešavanjima baze i važi
  /// za sve skenere; kontrolor ga ne može menjati sa kamere.
  ScanningMode _modeFor(EventDb? e) {
    final m = e?.settings.defaultMode ?? ScanningMode.framing;
    if (m == ScanningMode.wristbandPairing &&
        !(e?.settings.wristbandPairingEnabled ?? false)) {
      return ScanningMode.framing;
    }
    return m;
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    if (_isNfc) NfcReader.stop();
    _camera.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- pomoćno

  void _resetSteps() {
    _pairTicket = null;
    _compareA = null;
  }

  FeedbackKind _kindOf(ScanResult r) => switch (r) {
        ScanResult.valid => FeedbackKind.valid,
        ScanResult.match => FeedbackKind.match,
        ScanResult.cooldown || ScanResult.alreadyUsed => FeedbackKind.warning,
        ScanResult.mismatch => FeedbackKind.mismatch,
        ScanResult.invalid || ScanResult.blocked => FeedbackKind.invalid,
      };

  void _feedback(FeedbackKind kind, EventSettings s) {
    final mode = context.read<SettingsProvider>().feedbackMode;
    ScanFeedback.play(
      kind,
      mode: mode,
      sound: s.soundFeedback,
      vibrate: s.vibrationFeedback,
    );
  }

  /// Prikazuje rezultat i (ako treba) zakazuje automatsko zatvaranje.
  void _present(ValidationOutcome o, EventSettings s) {
    _feedback(_kindOf(o.result), s);
    _autoTimer?.cancel();
    final auto = o.autoAdvance ? o.screenMs : 0;
    setState(() => _outcome = o);
    if (widget.returnAfterScan && !_isNfc) _camera.stop();
    if (auto > 0) {
      _autoTimer = Timer(Duration(milliseconds: auto), _next);
    }
  }

  void _next() {
    _autoTimer?.cancel();
    if (!mounted) return;
    // Posle rezultata vraćamo se na početni ekran, osim usred
    // višekoračnog režima (narukvica, A/B) kada čekamo sledeći kod.
    if (widget.returnAfterScan && !_hasStep) {
      _outcome = null;
      Navigator.of(context).pop();
      return;
    }
    if (!_isNfc && widget.returnAfterScan) _camera.start();
    setState(() {
      _outcome = null;
      _busy = false;
      _lastCode = null;
    });
  }

  void _sendWebhook(EventSettings s, EventsProvider data) {
    if (!s.webhookEnabled || s.webhookUrl.isEmpty) return;
    final logs = data.logs(dbId: widget.dbId);
    if (logs.isEmpty) return;
    WebhookService.dispatch(s, logs.first);
  }

  // ------------------------------------------------------------- skeniranje

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_busy || _outcome != null) return;
    final raw =
        capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;
    await _accept(raw.trim());
  }

  /// Zajedničko za kameru i NFC: odbacuje isti kod pročitan dvaput zaredom.
  Future<void> _accept(String code) async {
    if (_busy || _outcome != null) return;
    final now = DateTime.now();
    if (code == _lastCode && now.difference(_lastAt).inMilliseconds < 1500) {
      return;
    }
    _lastCode = code;
    _lastAt = now;
    await _handleCode(code);
  }

  Future<void> _manualEntry() async {
    if (_busy || _outcome != null) return;
    final data = context.read<EventsProvider>();
    final code = await showManualEntrySheet(
      context,
      data: data,
      dbId: widget.dbId,
      title: _stepTitle(),
    );
    if (code == null || !mounted) return;
    await _handleCode(code);
  }

  String _stepTitle() {
    if (_mode == ScanningMode.wristbandPairing && _pairTicket != null) {
      return 'Kod narukvice';
    }
    if (_mode == ScanningMode.abCompare) {
      return _compareA == null ? 'Kod A' : 'Kod B';
    }
    return 'Ručni unos koda';
  }

  Future<void> _handleCode(String code) async {
    final data = context.read<EventsProvider>();
    final user = context.read<AuthProvider>().user;
    final event = data.eventById(widget.dbId);
    if (user == null || event == null) return;
    final s = event.settings;

    setState(() => _busy = true);

    switch (_mode) {
      case ScanningMode.framing:
      case ScanningMode.nfc:
        PostScanData? post;
        if (s.prompts.active) {
          post = await showPostScanSheet(
            context,
            prompts: s.prompts,
            barcode: code,
          );
          if (!mounted) return;
        }
        final o = data.validate(
          dbId: widget.dbId,
          barcode: code,
          user: user,
          postScan: post,
          mode: _mode,
        );
        _sendWebhook(s, data);
        _present(o, s);

      case ScanningMode.wristbandPairing:
        final t = _pairTicket;
        if (t == null) {
          final start = data.startPairing(
            dbId: widget.dbId,
            barcode: code,
            user: user,
          );
          if (start.error != null) {
            _present(start.error!, s);
          } else {
            _feedback(FeedbackKind.click, s);
            setState(() {
              _pairTicket = start.ticket;
              _busy = false;
            });
          }
        } else {
          final o = data.completePairing(
            dbId: widget.dbId,
            ticketId: t.id,
            wristbandCode: code,
            user: user,
          );
          if (o.result == ScanResult.valid) {
            _sendWebhook(s, data);
            _pairTicket = null;
          }
          _present(o, s);
        }

      case ScanningMode.abCompare:
        final a = _compareA;
        if (a == null) {
          _feedback(FeedbackKind.click, s);
          setState(() {
            _compareA = code;
            _busy = false;
          });
        } else {
          final o = data.compareCodes(
            dbId: widget.dbId,
            a: a,
            b: code,
            user: user,
          );
          _sendWebhook(s, data);
          _compareA = null;
          _present(o, s);
        }

      case ScanningMode.batch:
        final exists = _batch.any((c) => c.toLowerCase() == code.toLowerCase());
        if (!exists) {
          _batch.add(code);
          _feedback(FeedbackKind.click, s);
        }
        setState(() => _busy = false);
    }
  }

  Future<void> _reviewBatch() async {
    final ok = await showBatchSheet(context, codes: _batch);
    if (!mounted) return;
    setState(() {});
    if (ok != true || _batch.isEmpty) return;
    final data = context.read<EventsProvider>();
    final user = context.read<AuthProvider>().user;
    final event = data.eventById(widget.dbId);
    if (user == null || event == null) return;
    setState(() => _busy = true);
    final o = data.validateBatch(
      dbId: widget.dbId,
      codes: List<String>.of(_batch),
      user: user,
    );
    _batch.clear();
    _present(o, event.settings);
  }

  // ------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final data = context.watch<EventsProvider>();
    final settings = context.watch<SettingsProvider>();
    final event = data.eventById(widget.dbId);
    if (event == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Baza više ne postoji.')),
      );
    }
    final s = event.settings;
    // Ako admin promeni režim dok je skener otvoren, odmah ga primenjujemo.
    final mode = _modeFor(event);
    if (mode != _mode) {
      final wasNfc = _isNfc;
      _mode = mode;
      _resetSteps();
      if (mode != ScanningMode.batch) _batch.clear();
      if (wasNfc && !_isNfc) NfcReader.stop();
      if (!wasNfc && _isNfc) {
        _camera.stop();
        _nfcAvailable = null;
        _startNfc();
      }
    }
    final outcome = _outcome;

    return PopScope(
      canPop: outcome == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && outcome != null) _next();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (_isNfc)
              _NfcWaiting(
                available: _nfcAvailable,
                error: _nfcError,
                onRetry: _startNfc,
              )
            else ...[
              MobileScanner(
                controller: _camera,
                onDetect: _onDetect,
                errorBuilder: (context, error, child) =>
                    _CameraError(message: error.errorDetails?.message),
              ),
              const IgnorePointer(child: _FramePainterBox()),
            ],
            SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    title: event.name,
                    subtitle: '${s.workflow.label} · ${_mode.label}',
                    torch: _torch,
                    feedback: settings.feedbackMode,
                    onBack: () => Navigator.maybePop(context),
                    camera: !_isNfc,
                    onTorch: () async {
                      await _camera.toggleTorch();
                      if (mounted) setState(() => _torch = !_torch);
                    },
                    onSwitch: () => _camera.switchCamera(),
                    onFeedback: settings.cycleFeedbackMode,
                  ),
                  const SizedBox(height: 10),
                  _StepBanner(
                      text: _bannerText(),
                      onCancel: _hasStep ? () => setState(_resetSteps) : null),
                  const Spacer(),
                  if (s.allowManualEntry || _mode == ScanningMode.batch)
                    _BottomPanel(
                      manual: s.allowManualEntry,
                      onManual: _manualEntry,
                      batchCount:
                          _mode == ScanningMode.batch ? _batch.length : null,
                      onBatch: _reviewBatch,
                    ),
                ],
              ),
            ),
            if (outcome != null)
              ResultOverlay(
                outcome: outcome,
                onNext: _next,
                autoMs: outcome.autoAdvance ? outcome.screenMs : 0,
              ),
          ],
        ),
      ),
    );
  }

  bool get _hasStep => _pairTicket != null || _compareA != null;

  String _bannerText() {
    switch (_mode) {
      case ScanningMode.wristbandPairing:
        final t = _pairTicket;
        return t == null
            ? 'Korak 1/2: skenirajte kartu'
            : 'Korak 2/2: skenirajte narukvicu za ${t.barcode}';
      case ScanningMode.abCompare:
        final a = _compareA;
        return a == null ? 'Skenirajte kod A' : 'A: $a — skenirajte kod B';
      case ScanningMode.batch:
        return 'Skenirajte kodove, pa pritisnite "Proveri"';
      case ScanningMode.framing:
        return 'Usmerite kameru na barkod ili QR kod';
      case ScanningMode.nfc:
        return 'Prislonite NFC karticu uz poleđinu telefona';
    }
  }
}

// ================================================================= delovi

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.title,
    required this.subtitle,
    required this.torch,
    required this.feedback,
    required this.onBack,
    required this.onTorch,
    required this.onSwitch,
    required this.onFeedback,
    this.camera = true,
  });

  /// Dugmad za blic i promenu kamere prikazuju se samo kad radi kamera.
  final bool camera;
  final String title;
  final String subtitle;
  final bool torch;
  final FeedbackMode feedback;
  final VoidCallback onBack;
  final VoidCallback onTorch;
  final VoidCallback onSwitch;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          _RoundButton(icon: Icons.arrow_back_rounded, onTap: onBack),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          _RoundButton(icon: feedback.icon, onTap: onFeedback),
          if (camera) ...[
            const SizedBox(width: 8),
            _RoundButton(
              icon: torch ? Icons.flash_on_rounded : Icons.flash_off_rounded,
              onTap: onTorch,
              active: torch,
            ),
            const SizedBox(width: 8),
            _RoundButton(icon: Icons.cameraswitch_rounded, onTap: onSwitch),
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? AppColors.brandBright : Colors.black54,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(
            icon,
            size: 22,
            color: active ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _StepBanner extends StatelessWidget {
  const _StepBanner({required this.text, this.onCancel});

  final String text;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
          ),
          if (onCancel != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onCancel,
              child: const Icon(Icons.close_rounded,
                  color: Colors.white70, size: 18),
            ),
          ],
        ],
      ),
    );
  }
}

class _BottomPanel extends StatelessWidget {
  const _BottomPanel({
    required this.manual,
    required this.onManual,
    required this.batchCount,
    required this.onBatch,
  });

  final bool manual;
  final VoidCallback onManual;
  final int? batchCount;
  final VoidCallback onBatch;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: const BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (manual || batchCount != null) ...[
            Row(
              children: [
                if (manual)
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white38),
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: onManual,
                      icon: const Icon(Icons.keyboard_rounded),
                      label: const Text('Ručni unos'),
                    ),
                  ),
                if (manual && batchCount != null) const SizedBox(width: 10),
                if (batchCount != null)
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brandBright,
                        foregroundColor: Colors.black,
                        minimumSize: const Size(0, 48),
                      ),
                      onPressed: onBatch,
                      icon: const Icon(Icons.checklist_rounded),
                      label: Text('Proveri ($batchCount)'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Zatamnjenje oko okvira i uglovi okvira.
class _FramePainterBox extends StatelessWidget {
  const _FramePainterBox();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.expand(child: CustomPaint(painter: _FramePainter()));
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.68;
    final rect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.42),
        width: side,
        height: side,
      ),
      const Radius.circular(24),
    );

    final scrim = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(rect)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(
        scrim, Paint()..color = Colors.black.withValues(alpha: 0.45));

    canvas.drawRRect(
      rect,
      Paint()
        ..color = AppColors.brandBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _CameraError extends StatelessWidget {
  const _CameraError({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.no_photography_outlined,
              color: Colors.white70, size: 56),
          const SizedBox(height: 16),
          const Text(
            'Kamera nije dostupna',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Dozvolite pristup kameri u podešavanjima telefona ili koristite '
            '"Ručni unos".${message == null ? '' : '\n\n$message'}',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

/// Ekran NFC režima: kamera je ugašena, čeka se da se prisloni kartica.
class _NfcWaiting extends StatelessWidget {
  const _NfcWaiting({
    required this.available,
    required this.error,
    required this.onRetry,
  });

  final bool? available;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final off = available == false;
    return Container(
      color: const Color(0xFF141413),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: off ? Colors.white24 : AppColors.brandBright,
                width: 2,
              ),
            ),
            child: Icon(
              off ? Icons.portable_wifi_off_rounded : Icons.nfc_rounded,
              size: 60,
              color: off ? Colors.white54 : Colors.white,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            available == null
                ? 'Pokrećem NFC…'
                : off
                    ? 'NFC nije dostupan'
                    : 'Prislonite karticu',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            off
                ? 'Uključite NFC u podešavanjima telefona ili koristite '
                    '"Ručni unos". Ako telefon nema NFC, admin treba da '
                    'promeni način skeniranja u podešavanjima baze.'
                : error ??
                    'Držite karticu uz poleđinu telefona dok ne zavibrira.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: error != null && !off
                  ? AppColors.resultWarning
                  : Colors.white70,
            ),
          ),
          if (off) ...[
            const SizedBox(height: 20),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.transparent,
                side: const BorderSide(color: Colors.white38),
              ),
              onPressed: onRetry,
              child: const Text('Pokušaj ponovo'),
            ),
          ],
        ],
      ),
    );
  }
}
