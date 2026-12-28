import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:radiomadhuban/domain/models/broadcast_time.dart';
import 'package:radiomadhuban/domain/models/episode_catalog.dart';

void main() {
  final catalog = EpisodeCatalog.fromJson({
    'version': 1,
    'programs': [
      {
        'id': 'late',
        'name': 'L',
        'days': [6, 7, 6, 9, 'x'],
        'broadcastTime': '20:00',
        'topic': 'Music',
      },
      {
        'id': 'early',
        'name': 'E',
        'group': 'Weekends',
        'broadcastTime': '06:00',
        'since': 2012,
        'topic': ' music ',
      },
      {'id': 'daily', 'name': 'D', 'group': 'Weekdays', 'nameHindi': 'द'},
      {'id': 'series', 'name': 'S', 'group': 'Series'},
    ],
    'episodes': [
      {
        'id': '1',
        'title': '1',
        'file': '1',
        'programId': 'late',
        'broadcastAt': '2025-01-02',
      },
      {
        'id': '2',
        'title': '2',
        'file': '2',
        'programId': 'late',
        'broadcastAt': '2026-01-02',
      },
      {'id': '3', 'title': '3', 'file': '3', 'programId': 'late'},
    ],
  });

  test('programs of a day, by time', () {
    List<String> on(int day, [int from = 0, int to = 24]) => [
      for (final recordings in catalog.airingOn(
        day,
        fromHour: from,
        toHour: to,
      ))
        recordings.program.id,
    ];
    expect(on(6), ['early', 'late']);
    expect(on(6, 18, 22), ['late']);
    expect(on(1), ['daily']);
    // Its time isn't known, so it can't be said to be in the morning.
    expect(on(1, 6, 12), isEmpty);
  });

  test('daily or weekly, topics and years', () {
    final programs = {for (final p in catalog.programs) p.id: p};
    expect(programs['daily']!.isDaily, isTrue);
    expect(programs['late']!.isDaily, isFalse);
    expect(programs['late']!.days, [6, 7]);
    expect(programs['early']!.since, 2012);
    final music = catalog.byTopic().single;
    expect(music.topic, 'Music');
    expect(music.programs, hasLength(2));
    final late = catalog.withKey('late')!;
    expect(late.years, [2026, 2025]);
    expect(late.inYear(2025).single.id, '1');
  });

  test('the new fields survive saving', () {
    final again = EpisodeCatalog.fromJson(catalog.toJson());
    expect(again.toJson(), catalog.toJson());
  });

  test('how many days ago, by the date in India', () {
    // 00:30 on 28 December in India.
    withClock(Clock.fixed(DateTime.utc(2026, 12, 27, 19)), () {
      expect(BroadcastTime.tryParse('2026-12-28')!.daysAgo, 0);
      expect(BroadcastTime.tryParse('2026-12-27T23:00')!.daysAgo, 1);
    });
  });
}
