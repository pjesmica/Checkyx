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
import '../../services/scan_feedback.dart';
import '../../services/webhook_service.dart';
import 'result_overlay.dart';
import 'scanner_sheets.dart';

/// Skener ulaza. Rezultat se prikazuje preko celog ekrana.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({super.key, required this.dbId});

  final String dbId;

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

  @override
  void initState() {
    super.initState();
    final e = context.read<EventsProvider>().eventById(widget.dbId);
    _mode = _initialMode(e);
  }

  ScanningMode _initialMode(EventDb? e) {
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
    _camera.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------- pomoćno

  void _resetSteps() {
    _pairTicket = null;
    _compareA = null;
  }

  void _setMode(ScanningMode m) {
    if (m == _mode) return;
    setState(() {
      _mode = m;
      _resetSteps();
    });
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
    var auto = 0;
    final kiosk = _mode == ScanningMode.kiosk;
    if (o.autoAdvance || kiosk) {
      auto = o.screenMs > 0 ? o.screenMs : (kiosk ? 1500 : 0);
    }
    setState(() => _outcome = o);
    if (auto > 0) {
      _autoTimer = Timer(Duration(milliseconds: auto), _next);
    }
  }

  void _next() {
    _autoTimer?.cancel();
    if (!mounted) return;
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
    final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
    if (raw == null || raw.trim().isEmpty) return;
    final code = raw.trim();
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
      case ScanningMode.kiosk:
        PostScanData? post;
        if (s.prompts.active && _mode != ScanningMode.kiosk) {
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
        final exists =
            _batch.any((c) => c.toLowerCase() == code.toLowerCase());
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
    final modes = [
      for (final m in ScanningMode.values)
        if (m != ScanningMode.wristbandPairing || s.wristbandPairingEnabled) m,
    ];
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
            MobileScanner(
              controller: _camera,
              onDetect: _onDetect,
              errorBuilder: (context, error, child) =>
                  _CameraError(message: error.errorDetails?.message),
            ),
            const IgnorePointer(child: _FramePainterBox()),
            SafeArea(
              child: Column(
                children: [
                  _TopBar(
                    title: event.name,
                    subtitle: '${s.workflow.label} · ${_mode.label}',
                    torch: _torch,
                    feedback: settings.feedbackMode,
                    onBack: () => Navigator.maybePop(context),
                    onTorch: () async {
                      await _camera.toggleTorch();
                      if (mounted) setState(() => _torch = !_torch);
                    },
                    onSwitch: () => _camera.switchCamera(),
                    onFeedback: settings.cycleFeedbackMode,
                  ),
                  const SizedBox(height: 10),
                  _StepBanner(text: _bannerText(), onCancel: _hasStep ? () => setState(_resetSteps) : null),
                  const Spacer(),
                  _BottomPanel(
                    modes: modes,
                    mode: _mode,
                    onMode: _setMode,
                    manual: s.allowManualEntry,
                    onManual: _manualEntry,
                    batchCount: _mode == ScanningMode.batch ? _batch.length : null,
                    onBatch: _reviewBatch,
                  ),
                ],
              ),
            ),
            if (outcome != null)
              ResultOverlay(
                outcome: outcome,
                onNext: _next,
                autoMs: (outcome.autoAdvance || _mode == ScanningMode.kiosk)
                    ? (outcome.screenMs > 0
                        ? outcome.screenMs
                        : (_mode == ScanningMode.kiosk ? 1500 : 0))
                    : 0,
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
      case ScanningMode.kiosk:
        return 'Kiosk: rezultat se sam zatvara';
      case ScanningMode.framing:
        return 'Usmerite kameru na barkod ili QR kod';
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
  });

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
                    fontWeight: FontWeight.w800,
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
          const SizedBox(width: 8),
          _RoundButton(
            icon: torch ? Icons.flash_on_rounded : Icons.flash_off_rounded,
            onTap: onTorch,
            active: torch,
          ),
          const SizedBox(width: 8),
          _RoundButton(icon: Icons.cameraswitch_rounded, onTap: onSwitch),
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
    required this.modes,
    required this.mode,
    required this.onMode,
    required this.manual,
    required this.onManual,
    required this.batchCount,
    required this.onBatch,
  });

  final List<ScanningMode> modes;
  final ScanningMode mode;
  final ValueChanged<ScanningMode> onMode;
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final m in modes)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      avatar: Icon(
                        m.icon,
                        size: 18,
                        color: m == mode ? Colors.black : Colors.white70,
                      ),
                      label: Text(m.label),
                      selected: m == mode,
                      showCheckmark: false,
                      selectedColor: AppColors.brandBright,
                      backgroundColor: Colors.white12,
                      side: BorderSide.none,
                      labelStyle: TextStyle(
                        color: m == mode ? Colors.black : Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      onSelected: (_) => onMode(m),
                    ),
                  ),
              ],
            ),
          ),
          if (manual || batchCount != null) ...[
            const SizedBox(height: 10),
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
    canvas.drawPath(scrim, Paint()..color = Colors.black.withValues(alpha: 0.45));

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
              fontWeight: FontWeight.w800,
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
