import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/i18n/language.dart';
import 'package:cuddly_waffle/ui/background_strings.dart';
import 'package:cuddly_waffle/ui/history_strings.dart';
import 'package:cuddly_waffle/ui/rules_strings.dart';
import 'package:cuddly_waffle/ui/temperature_model.dart';
import 'package:cuddly_waffle/ui/ui_strings.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';

/// How each language writes numbers, sizes, times and dates.
void main() {
  tearDown(() => Language.instance.reset());

  /// Spaces that never break look like others in a failure.
  String plain(String text) => text.replaceAll('\u00A0', '_');

  void inEvery(
    String what,
    Object? Function() read,
    Map<UiLanguage, Object?> expected,
  ) {
    for (final language in UiLanguage.values) {
      test('$what in ${language.ownName}', () {
        Language.instance.reset(language);
        final got = read();
        expect(
          got is List<String> ? got.map(plain).toList() : plain('$got'),
          expected[language],
        );
      });
    }
  }

  inEvery(
    'numbers',
    () => [
      for (final number in [0, 999, 4737, 1234567]) UiStrings.number(number),
    ],
    {
      UiLanguage.vi: ['0', '999', '4.737', '1.234.567'],
      UiLanguage.en: ['0', '999', '4,737', '1,234,567'],
      UiLanguage.ja: ['0', '999', '4,737', '1,234,567'],
      UiLanguage.ru: ['0', '999', '4_737', '1_234_567'],
    },
  );

  inEvery(
    'sizes',
    () => [
      for (final bytes in [
        512,
        3400,
        659000000,
        6540000000,
        7000000000,
        21400000000,
      ])
        BackgroundStrings.memory(bytes),
      BackgroundStrings.memory(6540000000, approximate: true),
    ],
    {
      UiLanguage.vi: [
        '512 B', '3 KB', '659 MB', '6,5 GB', '7,0 GB', '21 GB', '≈6,5 GB', //
      ],
      UiLanguage.en: [
        '512 B', '3 KB', '659 MB', '6.5 GB', '7.0 GB', '21 GB', '≈6.5 GB', //
      ],
      UiLanguage.ja: [
        '512 B', '3 KB', '659 MB', '6.5 GB', '7.0 GB', '21 GB', '≈6.5 GB', //
      ],
      UiLanguage.ru: [
        '512_Б', '3_КБ', '659_МБ', '6,5_ГБ', '7,0_ГБ', '21_ГБ', '≈6,5_ГБ', //
      ],
    },
  );

  final thursday = DateTime(2026, 12, 24, 8, 5);
  inEvery(
    'dates',
    () => [
      UiStrings.date(thursday),
      HistoryStrings.date(DateTime(2025, 5, 4), thursday),
      HistoryStrings.month(DateTime(2026, 12)),
      HistoryStrings.weekRow(DateTime(2026, 12, 17), DateTime(2026, 12, 24)),
      HistoryStrings.weekdays.join(' '),
    ],
    {
      UiLanguage.vi: [
        'Thứ Năm, 24 tháng 12',
        'Chủ Nhật, 4 tháng 5, 2025',
        'Tháng 12, 2026',
        'T5 17',
        'T2 T3 T4 T5 T6 T7 CN',
      ],
      UiLanguage.en: [
        'Thursday, December 24',
        'Sunday, May 4, 2025',
        'December 2026',
        'Thu 17',
        'Mon Tue Wed Thu Fri Sat Sun',
      ],
      UiLanguage.ja: [
        '12月24日(木)',
        '2025年5月4日(日)',
        '2026年12月',
        '17日(木)',
        '月 火 水 木 金 土 日',
      ],
      UiLanguage.ru: [
        'четверг, 24 декабря',
        'воскресенье, 4 мая 2025 г.',
        'декабрь 2026 г.',
        'чт, 17',
        'пн вт ср чт пт сб вс',
      ],
    },
  );

  inEvery(
    'times of day',
    () => [UiStrings.clock(thursday), UiStrings.hour(7), UiStrings.hour(24)],
    {
      UiLanguage.vi: ['08:05', '7h', '24h'],
      UiLanguage.en: ['08:05', '7:00', '24:00'],
      UiLanguage.ja: ['08:05', '7時', '24時'],
      UiLanguage.ru: ['08:05', '7:00', '24:00'],
    },
  );

  const durations = [
    Duration.zero,
    Duration(seconds: 42),
    Duration(minutes: 1),
    Duration(minutes: 42),
    Duration(hours: 1),
    Duration(hours: 1, minutes: 4),
    Duration(hours: 21, minutes: 44),
  ];
  inEvery(
    'durations in sentences',
    () => [for (final time in durations) UiStrings.durationWords(time)],
    {
      UiLanguage.vi: [
        'dưới 1 phút',
        'dưới 1 phút',
        '1 phút',
        '42 phút',
        '1 giờ',
        '1 giờ 4 phút',
        '21 giờ 44 phút',
      ],
      UiLanguage.en: [
        'less than a minute',
        'less than a minute',
        '1_minute',
        '42_minutes',
        '1_hour',
        '1_hour 4_minutes',
        '21_hours 44_minutes',
      ],
      UiLanguage.ja: ['1分未満', '1分未満', '1分', '42分', '1時間', '1時間4分', '21時間44分'],
      UiLanguage.ru: [
        'меньше минуты',
        'меньше минуты',
        '1_мин',
        '42_мин',
        '1_ч',
        '1_ч 4_мин',
        '21_ч 44_мин',
      ],
    },
  );
  inEvery(
    'durations to the second',
    () => [
      for (final time in const [
        Duration(seconds: 1),
        Duration(seconds: 42),
        Duration(minutes: 5),
        Duration(minutes: 5, seconds: 21),
      ])
        UiStrings.durationExact(time),
    ],
    {
      UiLanguage.vi: ['1 giây', '42 giây', '5 phút', '5 phút 21 giây'],
      UiLanguage.en: [
        '1_second',
        '42_seconds',
        '5_minutes',
        '5_minutes 21_seconds',
      ],
      UiLanguage.ja: ['1秒', '42秒', '5分', '5分21秒'],
      UiLanguage.ru: ['1_с', '42_с', '5_мин', '5_мин 21_с'],
    },
  );
  inEvery(
    'durations in columns',
    () => [for (final time in durations) UiStrings.durationShortOrZero(time)],
    {
      UiLanguage.vi: ['0p', '<1p', '1p', '42p', '1h00', '1h04', '21h44'],
      UiLanguage.en: ['0m', '<1m', '1m', '42m', '1h', '1h_4m', '21h_44m'],
      UiLanguage.ja: ['0分', '<1分', '1分', '42分', '1時間', '1時間4分', '21時間44分'],
      UiLanguage.ru: ['0м', '<1м', '1м', '42м', '1ч', '1ч_4м', '21ч_44м'],
    },
  );

  inEvery(
    'counted apps',
    () => [
      for (final count in [0, 1, 2, 5, 11, 21, 22, 25, 1000])
        RulesStrings.showMoreApps(count),
    ],
    {
      UiLanguage.vi: [
        for (final count in [
          '0',
          '1',
          '2',
          '5',
          '11',
          '21',
          '22',
          '25',
          '1.000',
        ])
          'Xem thêm $count app',
      ],
      UiLanguage.en: [
        'Show 0 more apps',
        'Show 1 more app',
        for (final count in ['2', '5', '11', '21', '22', '25', '1,000'])
          'Show $count more apps',
      ],
      UiLanguage.ja: [
        for (final count in [
          '0',
          '1',
          '2',
          '5',
          '11',
          '21',
          '22',
          '25',
          '1,000',
        ])
          '残り$count個のアプリを表示',
      ],
      UiLanguage.ru: [
        'Показать ещё 0 приложений',
        'Показать ещё 1 приложение',
        'Показать ещё 2 приложения',
        'Показать ещё 5 приложений',
        'Показать ещё 11 приложений',
        'Показать ещё 21 приложение',
        'Показать ещё 22 приложения',
        'Показать ещё 25 приложений',
        'Показать ещё 1_000 приложений',
      ],
    },
  );
  inEvery(
    'one and many names',
    () => [
      for (final count in [1, 21])
        VolumeStrings.imageInUse(
          List.filled(count, 'x'),
        ).replaceAll(RegExp('x([,、] ?x)*'), 'x'),
    ],
    {
      UiLanguage.vi: List.filled(
        2,
        'Chưa xoá: image này đang được container x dùng.',
      ),
      UiLanguage.en: [
        'Not deleted: this image is in use by the container x.',
        'Not deleted: this image is in use by the containers x.',
      ],
      UiLanguage.ja: List.filled(2, '削除していません。このイメージはコンテナxが使っています。'),
      UiLanguage.ru: [
        'Образ не удалён: его использует контейнер x.',
        'Образ не удалён: его используют контейнеры x.',
      ],
    },
  );
  inEvery(
    'no and one app in the background',
    () => [
      for (final count in [0, 1, 2])
        BackgroundStrings.headline(
          count,
        ).map((part) => part.text).join().replaceAll('\u200B', ''),
    ],
    {
      UiLanguage.vi: [
        'Không có app nào chạy ngầm.',
        'Có 1 app đang chạy ngầm.',
        'Có 2 app đang chạy ngầm.',
      ],
      UiLanguage.en: [
        'No apps are running in the background.',
        '1 app is running in the background.',
        '2 apps are running in the background.',
      ],
      UiLanguage.ja: [
        'バックグラウンドで動作中のアプリはありません。',
        'バックグラウンドで1個のアプリが動作しています。',
        'バックグラウンドで2個のアプリが動作しています。',
      ],
      UiLanguage.ru: [
        'В фоне нет работающих приложений.',
        'В фоне работает 1 приложение.',
        'В фоне работают 2 приложения.',
      ],
    },
  );

  TemperatureSample reading(
    int hour,
    int minute,
    double? celsius, [
    HeatLevel? level,
  ]) => TemperatureSample(
    time: DateTime(2026, 12, 23, hour, minute),
    celsius: celsius,
    level: level,
  );
  final inDegrees = [
    reading(9, 15, 38.4, HeatLevel.normal),
    reading(14, 20, 70.6, HeatLevel.warm),
    reading(15, 20, 56.2),
  ];
  final inWords = [
    reading(9, 15, null, HeatLevel.normal),
    reading(14, 20, null, HeatLevel.hot),
    reading(15, 20, null, HeatLevel.warm),
  ];
  inEvery(
    'how hot the Mac is',
    () => [
      BackgroundStrings.processor,
      BackgroundStrings.celsius(56.2),
      BackgroundStrings.celsius(99.5),
      BackgroundStrings.hottestToday(inDegrees)!,
      BackgroundStrings.temperature,
      HeatLevel.values.map(BackgroundStrings.heatLevel).join(' / '),
      BackgroundStrings.hottestToday(inWords)!,
      BackgroundStrings.temperatureStrip(inDegrees: true),
      BackgroundStrings.temperatureStrip(inDegrees: false),
      BackgroundStrings.temperatureHour(
        const TemperatureHour(14, low: 47.6, high: 70.6),
      ),
      // The same number twice says it once.
      BackgroundStrings.temperatureHour(
        const TemperatureHour(9, low: 38.2, high: 38.4),
      ),
      BackgroundStrings.temperatureHour(const TemperatureHour(11)),
      BackgroundStrings.temperatureHour(
        const TemperatureHour(14, level: HeatLevel.hot),
      ),
      BackgroundStrings.temperatureStep(
        TemperatureCell(
          DateTime(2026, 12, 23, 14, 20),
          DateTime(2026, 12, 23, 14, 25),
          celsius: 70.6,
          level: HeatLevel.warm,
        ),
      ),
    ],
    {
      UiLanguage.vi: [
        'Bộ xử lý',
        '56_°C',
        '100_°C',
        'cao nhất hôm nay 71_°C lúc 14:20',
        'Nhiệt độ',
        'bình thường / ấm / nóng / rất nóng',
        'cao nhất hôm nay là nóng, lúc 14:20',
        'Nhiệt độ bộ xử lý hôm nay',
        'Nhiệt độ của máy hôm nay',
        '14h, từ 48_°C đến 71_°C',
        '9h, 38_°C',
        '11h, không đo',
        '14h, nóng',
        '14:20 đến 14:25, 71_°C',
      ],
      UiLanguage.en: [
        'Processor',
        '56_°C',
        '100_°C',
        'highest today 71_°C at 14:20',
        'Temperature',
        'normal / warm / hot / very hot',
        'highest today was hot, at 14:20',
        'Processor temperature today',
        "Your Mac's temperature today",
        '14:00, 48_°C to 71_°C',
        '9:00, 38_°C',
        '11:00, not measured',
        '14:00, hot',
        '14:20 to 14:25, 71_°C',
      ],
      UiLanguage.ja: [
        'プロセッサ',
        '56°C',
        '100°C',
        '今日の最高は71°C（14:20）',
        '温度',
        '通常 / やや高い / 高い / 非常に高い',
        '今日の最高は「高い」（14:20）',
        '今日のプロセッサ温度',
        '今日のMacの温度',
        '14時、48°C〜71°C',
        '9時、38°C',
        '11時、計測なし',
        '14時、高い',
        '14:20〜14:25、71°C',
      ],
      UiLanguage.ru: [
        'Процессор',
        '56_°C',
        '100_°C',
        'максимум за сегодня — 71_°C в 14:20',
        'Температура',
        'нормальная / повышенная / высокая / очень высокая',
        'максимум за сегодня — высокая, в 14:20',
        'Температура процессора сегодня',
        'Температура Mac сегодня',
        '14:00, от 48_°C до 71_°C',
        '9:00, 38_°C',
        '11:00, нет измерений',
        '14:00, высокая',
        '14:20–14:25, 71_°C',
      ],
    },
  );

  test('a day that macOS called normal throughout has no highest worth a '
      'line, and degrees come before any level', () {
    Language.instance.reset(UiLanguage.vi);
    expect(
      BackgroundStrings.hottestToday([
        reading(9, 15, null, HeatLevel.normal),
        reading(9, 16, null, HeatLevel.normal),
      ]),
      isNull,
    );
    expect(BackgroundStrings.hottestToday(const []), isNull);
    expect(
      plain(BackgroundStrings.heatValue(celsius: 44.4, level: HeatLevel.hot)!),
      '44_°C',
    );
    expect(BackgroundStrings.heatValue(level: HeatLevel.veryHot), 'rất nóng');
    expect(BackgroundStrings.heatValue(), isNull);
  });
}
