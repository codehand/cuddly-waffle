/// How hot the Mac is, as the "Chạy ngầm" view shows it.
///
/// Pure functions and values, without Flutter imports, like
/// background_model.dart. The native side
/// (macos/Runner/TemperatureSensors.swift) only reads every sensor there is;
/// which of them count, and which values are impossible, is decided here,
/// where tests reach it. Why it works this way: docs/decisions/temperature.md.
///
/// Temperature is only shown. Nothing here knows the usage records, the
/// health score, the groups or the day strip.
library;

import 'day_model.dart';

/// What macOS itself says about the heat: ProcessInfo.thermalState, the
/// public way, with four levels and no degrees. It is what the view shows
/// when no sensor is usable, and the only thing that may ever call the Mac
/// "hot": chips differ, so a fixed number of degrees cannot.
enum HeatLevel {
  normal,
  warm,
  hot,
  veryHot;

  /// From the raw value of thermalState: 0 nominal, 1 fair, 2 serious and
  /// 3 critical. Anything else is no answer.
  static HeatLevel? ofThermalState(Object? state) =>
      state is int && state >= 0 && state < values.length
      ? values[state]
      : null;
}

/// One sensor as the native side reports it.
class SensorReading {
  const SensorReading(this.name, this.celsius);

  /// What macOS calls it, such as "pACC MTR Temp Sensor2".
  final String name;

  /// As macOS gives it, also when that is impossible.
  final double celsius;
}

/// One answer of the native side: every sensor, and the level of macOS.
class TemperatureReading {
  const TemperatureReading({this.sensors = const [], this.level});

  /// Whatever is not a sensor with a name and a number is left out, so an
  /// answer in another shape is an answer without sensors.
  factory TemperatureReading.fromChannel(Map<Object?, Object?> map) {
    final sensors = <SensorReading>[];
    if (map['sensors'] case final List<Object?> list) {
      for (final item in list) {
        if (item case {
          'name': final String name,
          'celsius': final num celsius,
        }) {
          sensors.add(SensorReading(name, celsius.toDouble()));
        }
      }
    }
    return TemperatureReading(
      sensors: sensors,
      level: HeatLevel.ofThermalState(map['level']),
    );
  }

  final List<SensorReading> sensors;
  final HeatLevel? level;
}

/// The sensors that say how hot the processor is, by the beginning of their
/// names, the best group first: the performance cores, then the efficiency
/// cores. These are the names of the M1 chips, the only ones this was
/// measured on. A chip that calls its sensors otherwise has no known sensor,
/// and the view shows the level of macOS in words until its names are added
/// here.
///
/// Everything else a Mac reports is left out on purpose: the power chips
/// ("PMU tdie", "PMU tdev"), the calibration values ("PMU tcal", always
/// 51.9), the disk, and the GPU, ANE and ISP sensors, which stood at exactly
/// 30.0 whatever the Mac did.
const List<String> processorSensors = [
  'pACC MTR Temp Sensor',
  'eACC MTR Temp Sensor',
];

/// Whether a processor can be this warm at all. A sensor that is switched
/// off says about -22 °C; a running chip is warmer than freezing, and it
/// turns itself off long before 125 °C.
bool isPossibleTemperature(double celsius) =>
    celsius.isFinite && celsius > 0 && celsius <= 125;

/// The temperature of the processor: the mean of the first group of
/// [processorSensors] that has a possible value, over its possible values
/// only. Null when no known sensor has one; a number is never made up from
/// the other sensors, and all sensors are never averaged.
double? processorTemperature(Iterable<SensorReading> sensors) {
  for (final group in processorSensors) {
    var sum = 0.0;
    var count = 0;
    for (final sensor in sensors) {
      if (!sensor.name.startsWith(group)) continue;
      if (!isPossibleTemperature(sensor.celsius)) continue;
      sum += sensor.celsius;
      count++;
    }
    if (count > 0) return sum / count;
  }
  return null;
}

/// What one reading said, once a minute.
class TemperatureSample {
  const TemperatureSample({required this.time, this.celsius, this.level});

  /// Null for an entry that is not a sample, or that says nothing. A stored
  /// number that is impossible is dropped like one from a sensor.
  static TemperatureSample? fromJson(Object? json) {
    if (json is! List || json.length < 3) return null;
    final [time, celsius, level, ...] = json;
    if (time is! int) return null;
    final degrees = celsius is num ? celsius / 10 : null;
    final sample = TemperatureSample(
      time: DateTime.fromMillisecondsSinceEpoch(time),
      celsius: degrees != null && isPossibleTemperature(degrees)
          ? degrees
          : null,
      level: HeatLevel.ofThermalState(level),
    );
    return sample.saysNothing ? null : sample;
  }

  final DateTime time;

  /// Of the processor, see [processorTemperature]; null when no known
  /// sensor was usable.
  final double? celsius;

  /// What macOS said; null when the native side did not say.
  final HeatLevel? level;

  bool get saysNothing => celsius == null && level == null;

  /// Time, tenths of a degree, level. A later version may add to the end.
  List<Object?> toJson() => [
    time.millisecondsSinceEpoch,
    if (celsius case final celsius?) (celsius * 10).round() else null,
    level?.index,
  ];
}

/// The samples of one day, in the order they were taken.
class TemperatureDay {
  TemperatureDay({required this.day});

  /// Throws on a damaged file; the caller treats that as no data.
  factory TemperatureDay.fromJson(Map<String, dynamic> json) {
    final day = TemperatureDay(day: DateTime.parse(json['day'] as String));
    for (final entry in json['samples'] as List) {
      final sample = TemperatureSample.fromJson(entry);
      if (sample != null) day.samples.add(sample);
    }
    return day;
  }

  /// Midnight at the start of the day.
  final DateTime day;
  final List<TemperatureSample> samples = [];

  Map<String, dynamic> toJson() => {
    'day': '${day.year}-${_two(day.month)}-${_two(day.day)}',
    'samples': [for (final sample in samples) sample.toJson()],
  };

  static String _two(int value) => value.toString().padLeft(2, '0');
}

/// The hottest of [samples] in degrees, the earliest when several are equal;
/// null when none has degrees.
///
/// "Highest today" is the highest one measured: the app reads once a minute,
/// so a short peak between two readings is never seen.
TemperatureSample? hottestOf(Iterable<TemperatureSample> samples) {
  TemperatureSample? hottest;
  for (final sample in samples) {
    final celsius = sample.celsius;
    if (celsius == null) continue;
    if (hottest == null || celsius > hottest.celsius!) hottest = sample;
  }
  return hottest;
}

/// The sample with the highest level of macOS, the earliest when several are
/// equal; null when none has a level.
TemperatureSample? highestLevelOf(Iterable<TemperatureSample> samples) {
  TemperatureSample? highest;
  for (final sample in samples) {
    final level = sample.level;
    if (level == null) continue;
    if (highest == null || level.index > highest.level!.index) {
      highest = sample;
    }
  }
  return highest;
}

/// One step of the strip: the hottest the Mac was measured in it.
class TemperatureCell extends TimeSpan {
  const TemperatureCell(super.start, super.end, {this.celsius, this.level});

  final double? celsius;
  final HeatLevel? level;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is TemperatureCell &&
      other.celsius == celsius &&
      other.level == level;

  @override
  int get hashCode => Object.hash(super.hashCode, celsius, level);

  @override
  String toString() => 'TemperatureCell($start, $celsius, ${level?.name})';
}

/// The samples of [day] as steps of [blockLength], like the strip of the Day
/// view, in time order. A step in which nothing was measured has no cell:
/// the strip stays empty there, as for the hours the Mac slept or the app
/// was closed.
List<TemperatureCell> temperatureCells(
  Iterable<TemperatureSample> samples, {
  required DateTime day,
}) {
  final dayStart = startOfDay(day);
  final step = blockLength.inMicroseconds;
  final degrees = <int, double>{};
  final levels = <int, HeatLevel>{};
  for (final sample in samples) {
    if (startOfDay(sample.time) != dayStart) continue;
    final index = sample.time.difference(dayStart).inMicroseconds ~/ step;
    if (sample.celsius case final celsius?) {
      final known = degrees[index];
      if (known == null || celsius > known) degrees[index] = celsius;
    }
    if (sample.level case final level?) {
      final known = levels[index];
      if (known == null || level.index > known.index) levels[index] = level;
    }
  }
  final steps = {...degrees.keys, ...levels.keys}.toList()..sort();
  return [
    for (final index in steps)
      TemperatureCell(
        dayStart.add(blockLength * index),
        dayStart.add(blockLength * (index + 1)),
        celsius: degrees[index],
        level: levels[index],
      ),
  ];
}

/// The hours the strip shows: those of the Day view, [base], so that both
/// strips of a day look alike, and more where the Mac was measured outside
/// them. The app measures whenever it runs, also at night when nobody works,
/// and the highest of today has to lie on the strip.
HourRange temperatureHours(
  Iterable<TemperatureSample> samples, {
  required DateTime day,
  HourRange base = HourRange.standard,
}) {
  final dayStart = startOfDay(day);
  var first = base.start;
  var last = base.end;
  for (final sample in samples) {
    if (startOfDay(sample.time) != dayStart) continue;
    final hour = sample.time.hour;
    if (hour < first) first = hour;
    if (hour + 1 > last) last = hour + 1;
  }
  return HourRange(first, last);
}

/// What one hour of the strip says to a screen reader.
class TemperatureHour {
  const TemperatureHour(this.hour, {this.low, this.high, this.level});

  /// 0 to 23.
  final int hour;

  /// The lowest and the highest measured in it, in degrees.
  final double? low;
  final double? high;

  /// The highest level of macOS in it.
  final HeatLevel? level;

  bool get isMeasured => high != null || level != null;
}

/// Every hour of [hours] on [day], up to the hour of [now] when the day is
/// today: an hour that has not begun has nothing to say, while an hour
/// without a reading says so.
List<TemperatureHour> temperatureByHour(
  Iterable<TemperatureSample> samples, {
  required DateTime day,
  required HourRange hours,
  DateTime? now,
}) {
  final dayStart = startOfDay(day);
  final lows = <int, double>{};
  final highs = <int, double>{};
  final levels = <int, HeatLevel>{};
  for (final sample in samples) {
    if (startOfDay(sample.time) != dayStart) continue;
    final hour = sample.time.hour;
    if (sample.celsius case final celsius?) {
      final low = lows[hour];
      final high = highs[hour];
      if (low == null || celsius < low) lows[hour] = celsius;
      if (high == null || celsius > high) highs[hour] = celsius;
    }
    if (sample.level case final level?) {
      final known = levels[hour];
      if (known == null || level.index > known.index) levels[hour] = level;
    }
  }
  var end = hours.end;
  if (now != null && startOfDay(now) == dayStart && now.hour + 1 < end) {
    end = now.hour + 1;
  }
  return [
    for (var hour = hours.start; hour < end; hour++)
      TemperatureHour(
        hour,
        low: lows[hour],
        high: highs[hour],
        level: levels[hour],
      ),
  ];
}

/// The two ends of the strip's scale of colours, in degrees. It is one fixed
/// scale for every Mac, wide enough for what processors do between idling
/// and their limit. It only draws a number as a colour; whether that is
/// "hot" for this chip is for macOS to say, see [HeatLevel].
const double coolestOnStrip = 30;
const double hottestOnStrip = 100;

/// Where [celsius] lies on the scale of the strip, from 0 to 1.
double shareOfDegrees(double celsius) =>
    ((celsius - coolestOnStrip) / (hottestOnStrip - coolestOnStrip)).clamp(
      0.0,
      1.0,
    );

/// Where a level of macOS lies on the same scale: the four of them in even
/// steps up to the hottest end. None is as pale as the coolest end: a level
/// is a class of its own, and even the lowest has to stand out clearly from
/// an hour without a reading.
double shareOfLevel(HeatLevel level) =>
    (level.index + 1) / HeatLevel.values.length;
