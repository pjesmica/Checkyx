import '../models/event_settings.dart';
import '../models/ticket.dart';
import 'demo_data.dart';

/// Jedna demo karta.
class DemoTicket {
  const DemoTicket({
    required this.tier,
    this.holder = '',
    this.notes = '',
    this.type = PassType.single,
    this.maxScans = 1,
    this.blockedReason,
  });

  final String tier;
  final String holder;
  final String notes;
  final PassType type;
  final int maxScans;

  /// Ako nije null, karta je blokirana sa ovim razlogom.
  final String? blockedReason;
}

/// Jedna demo baza (događaj) sa kartama.
class DemoEvent {
  const DemoEvent({
    required this.orgId,
    required this.name,
    required this.venue,
    required this.description,
    required this.daysAhead,
    required this.codePrefix,
    required this.tickets,
    this.settings = const EventSettings(),
    this.alreadyScanned = 0,
    this.gate = '',
  });

  final String orgId;
  final String name;
  final String venue;
  final String description;

  /// Koliko dana od danas je događaj (0 = danas).
  final int daysAhead;

  /// Početak barkoda (8 cifara); barkod je prefiks + redni broj (5 cifara).
  final String codePrefix;
  final List<DemoTicket> tickets;
  final EventSettings settings;

  /// Koliko je karata već skenirano (samo za današnje događaje).
  final int alreadyScanned;
  final String gate;
}

const _names = [
  'Milan Jovanović',
  'Jelena Petrović',
  'Nikola Nikolić',
  'Ivana Đorđević',
  'Dragan Ilić',
  'Marija Pavlović',
  'Stefan Marković',
  'Ana Stojanović',
  'Vladimir Kovačević',
  'Tamara Simić',
  'Nemanja Popović',
  'Jovana Lukić',
  'Miloš Todorović',
  'Snežana Babić',
  'Aleksandar Mitrović',
  'Katarina Kostić',
  'Bojan Radović',
  'Dragana Živković',
  'Uroš Stanković',
  'Milica Savić',
  'Zoran Vasić',
  'Gordana Tomić',
  'Lazar Đukić',
  'Teodora Milošević',
  'Đorđe Obradović',
  'Sanja Ristić',
  'Vuk Bogdanović',
  'Nevena Pešić',
  'Predrag Vuković',
  'Danijela Jakovljević',
];

/// Bioskopska sala: prodata mesta po redovima, tipovi karata u napomeni.
List<DemoTicket> _cinema({
  required int rows,
  required int seats,
  required int fillPercent,
  required int seed,
}) {
  const prices = [
    'Redovna · 690 RSD',
    'Redovna · 690 RSD',
    'Studentska · 550 RSD',
    'Redovna · 690 RSD',
    'Dečja · 490 RSD',
  ];
  return [
    for (var r = 0; r < rows; r++)
      for (var s = 1; s <= seats; s++)
        if ((r * 7 + s * 3 + seed) % 100 < fillPercent ||
            (r * 13 + s * 5 + seed) % 10 < fillPercent ~/ 10)
          DemoTicket(
            tier: 'Red ${String.fromCharCode(65 + r)}, sedište $s',
            notes: prices[(r + s + seed) % prices.length],
          ),
  ];
}

/// Pozorište: parter, lože i balkon, deo karata na ime (online prodaja).
List<DemoTicket> _theatre({required int seed, required int parterRows}) {
  final list = <DemoTicket>[];
  var n = seed;
  String holder() => (n++ % 3 == 0) ? '' : _names[n % _names.length];
  for (var r = 1; r <= parterRows; r++) {
    for (var s = 1; s <= 16; s++) {
      // Red 7 i 8, sedišta 11–16 su rezervisana za pretplatnike.
      final subscriber = (r == 7 || r == 8) && s >= 11;
      if (!subscriber && (r * 5 + s * 7 + seed) % 10 < 7) {
        list.add(DemoTicket(
          tier: 'Parter, red $r, sedište $s',
          holder: holder(),
          notes:
              r <= 6 ? 'I kategorija · 1.500 RSD' : 'II kategorija · 1.200 RSD',
        ));
      }
    }
  }
  for (final side in ['levo', 'desno']) {
    for (var l = 1; l <= 4; l++) {
      for (var m = 1; m <= 4; m++) {
        if ((l + m + seed) % 3 != 0) {
          list.add(DemoTicket(
            tier: 'Loža $l $side, mesto $m',
            holder: holder(),
            notes: 'Loža · 1.800 RSD',
          ));
        }
      }
    }
  }
  for (var r = 1; r <= 4; r++) {
    for (var s = 1; s <= 18; s++) {
      if ((r * 3 + s + seed) % 4 != 0) {
        list.add(DemoTicket(
          tier: 'Balkon, red $r, sedište $s',
          holder: holder(),
          notes: 'Balkon · 900 RSD',
        ));
      }
    }
  }
  // Pretplatnici sezone: jedan ulaz po predstavi.
  for (var i = 0; i < 12; i++) {
    list.add(DemoTicket(
      tier: 'Parter, red ${7 + i ~/ 6}, sedište ${11 + i % 6}',
      holder: _names[(i * 7 + seed) % _names.length],
      notes: 'Pretplata 2026/27',
    ));
  }
  // Službene propusnice.
  list.addAll(const [
    DemoTicket(
      tier: 'Protokol',
      holder: 'Gosti uprave',
      notes: 'Službena propusnica',
      type: PassType.staffPass,
      maxScans: 999,
    ),
    DemoTicket(
      tier: 'Akreditacija — mediji',
      holder: 'Novinarska ekipa',
      notes: 'Važi za dve osobe',
      type: PassType.limitedMulti,
      maxScans: 2,
    ),
  ]);
  return list;
}

/// Vraća listu u kojoj je karta na poziciji [index] blokirana.
List<DemoTicket> _block(List<DemoTicket> list, int index, String reason) {
  final t = list[index];
  return [
    ...list.sublist(0, index),
    DemoTicket(
      tier: t.tier,
      holder: t.holder,
      notes: t.notes,
      type: t.type,
      maxScans: t.maxScans,
      blockedReason: reason,
    ),
    ...list.sublist(index + 1),
  ];
}

/// Demo baze za Arena Cineplex i Srpsko narodno pozorište.
final List<DemoEvent> demoEvents = [
  DemoEvent(
    orgId: DemoData.arenaId,
    name: 'Avengers: Doomsday — premijera',
    venue: 'Arena Cineplex, Sala 1',
    description: 'Premijerna projekcija u 20:00 · 3D · 150 min',
    daysAhead: 4,
    codePrefix: '86101218',
    tickets: _block(
      _cinema(rows: 10, seats: 14, fillPercent: 85, seed: 1),
      57,
      'Karta refundirana',
    ),
    gate: 'Sala 1',
  ),
  DemoEvent(
    orgId: DemoData.arenaId,
    name: 'Dune: Part Three',
    venue: 'Arena Cineplex, Sala 2',
    description: 'Večernja projekcija u 21:30 · 2D · 165 min',
    daysAhead: 4,
    codePrefix: '86101219',
    tickets: _cinema(rows: 8, seats: 12, fillPercent: 60, seed: 4),
    gate: 'Sala 2',
  ),
  DemoEvent(
    orgId: DemoData.snpId,
    name: 'Gospođa ministarka',
    venue: 'SNP, Scena „Jovan Đorđević”',
    description: 'Branislav Nušić · komedija · početak u 19:30',
    daysAhead: 0,
    codePrefix: '86201214',
    tickets: _block(
      _theatre(seed: 2, parterRows: 14),
      41,
      'Prijavljena kao izgubljena, izdat duplikat',
    ),
    alreadyScanned: 38,
    gate: 'Glavni ulaz',
  ),
  DemoEvent(
    orgId: DemoData.snpId,
    name: 'Pokondirena tikva',
    venue: 'SNP, Scena „Pera Dobrinović”',
    description: 'Jovan Sterija Popović · komedija · početak u 20:00',
    daysAhead: 5,
    codePrefix: '86201219',
    tickets: _theatre(seed: 5, parterRows: 8),
    gate: 'Ulaz Pera Dobrinović',
  ),
  DemoEvent(
    orgId: DemoData.snpId,
    name: 'Labudovo jezero',
    venue: 'SNP, Scena „Jovan Đorđević”',
    description: 'P. I. Čajkovski · balet · početak u 19:00',
    daysAhead: 11,
    codePrefix: '86201225',
    tickets: _theatre(seed: 8, parterRows: 14),
    gate: 'Glavni ulaz',
  ),
];
