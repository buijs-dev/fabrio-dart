// Copyright (c) 2021 - 2026 Buijs Software
//
// Licensed under the Apache License, Version 2.0 (the "License"); you may not use this file except in compliance with
// the License. You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on
// an "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the License for the
// specific language governing permissions and limitations under the License.

import 'package:fabrio_core/fabrio_core.dart';

import 'src/budget.dart';

/// The speed of the types of dates and times, and the check that a change did not make them slower: see [runBudgets].
///
/// The yardstick is [DateTime] of the SDK, reading or writing the closest text it has. That text is always in UTC or
/// at an offset: text without one gives a local [DateTime], whose time zone the SDK asks the system for, which takes
/// many times as long on Linux and Windows as on macOS and would make the yardstick differ by machine.
void main() => runBudgets(
  file: 'benchmark/temporal_benchmark.dart',
  subject: 'fabrio_core',
  yardstick: 'DateTime',
  cases: _cases(),
);

/// The texts that the cases read, four of each.
const _dates = ['2026-10-31', '1999-02-28', '2024-02-29', '0812-03-04'];
const _times = ['09:30:00', '23:59:59.999999999', '00:00:00.5', '12:15:30.123'];
const _offsets = ['+01:00', 'Z', '-05:30', '+13:45'];
const _zones = ['Europe/Amsterdam', 'UTC', 'Asia/Kolkata', 'Pacific/Chatham'];
const _durations = ['P1DT2H30M', 'PT0.5S', '-PT1M30S', 'PT-1M-30S'];

List<BudgetCase> _cases() {
  final local = [for (var i = 0; i < 4; i++) '${_dates[i]}T${_times[i]}'];
  final offset = [for (var i = 0; i < 4; i++) '${local[i]}${_offsets[i]}'];
  return [
    ..._readCases(local, offset),
    ..._valueCases(offset),
  ];
}

/// The cases that read text: the [local] and [offset] date-times are built from the texts above.
List<BudgetCase> _readCases(List<String> local, List<String> offset) {
  final zoned = [for (var i = 0; i < 4; i++) '${offset[i]}[${_zones[i]}]'];
  final utcDates = [for (final date in _dates) '${date}T00:00:00Z'];
  final utcTimes = [for (final time in _times) '1970-01-01T${time}Z'];
  final utc = [for (final text in local) '${text}Z'];
  return [
    BudgetCase(
      name: 'read a date',
      budget: 30,
      subject: _reading(_dates, (text) => LocalDate.tryParse(text) != null),
      yardstick: _dateTime(utcDates),
    ),
    BudgetCase(
      name: 'read a time',
      budget: 22,
      subject: _reading(_times, (text) => LocalTime.tryParse(text) != null),
      yardstick: _dateTime(utcTimes),
    ),
    BudgetCase(
      name: 'read a local date-time',
      budget: 15,
      subject: _reading(local, (text) => LocalDateTime.tryParse(text) != null),
      yardstick: _dateTime(utc),
    ),
    BudgetCase(
      name: 'read an offset date-time',
      budget: 11,
      subject: _reading(offset, (text) => OffsetDateTime.tryParse(text) != null),
      yardstick: _dateTime(offset),
    ),
    BudgetCase(
      name: 'read a zoned date-time',
      budget: 6,
      subject: _reading(zoned, (text) => ZonedDateTime.tryParse(text) != null),
      yardstick: _dateTime(offset),
    ),
    BudgetCase(
      name: 'read a period',
      budget: 27,
      subject: _reading(const ['P1Y2M10D', 'P3M', '-P1Y', 'P-1Y-2M-3D'], (text) => Period.tryParse(text) != null),
      yardstick: _dateTime(utcDates),
    ),
    BudgetCase(
      name: 'read an instant',
      budget: 11,
      subject: _reading(offset, (text) => Instant.tryParse(text) != null),
      yardstick: _dateTime(offset),
    ),
    BudgetCase(
      name: 'read a duration',
      budget: 15,
      subject: _reading(_durations, (text) => IsoDuration.tryParse(text) != null),
      yardstick: _dateTime(utcDates),
    ),
    BudgetCase(
      name: 'reject a date-time that is no offset date-time',
      budget: 36,
      subject: _reading(local, (text) => OffsetDateTime.tryParse(text) == null),
      yardstick: _dateTime(utc),
    ),
  ];
}

/// The cases that write or compare the values of the [offset] date-times.
List<BudgetCase> _valueCases(List<String> offset) {
  final parsedOffsets = [for (final text in offset) OffsetDateTime.parse(text)];
  final parsedDateTimes = [for (final text in offset) DateTime.parse(text)];
  final parsedInstants = [for (final text in offset) Instant.parse(text)];
  final parsedDurations = [for (final text in _durations) IsoDuration.parse(text)];
  final durations = [for (final value in parsedDurations) value.toDuration()];
  return [
    BudgetCase(
      name: 'write an instant',
      budget: 3.5,
      subject: (i) => parsedInstants[i & 3].toString().isNotEmpty,
      yardstick: (i) => parsedDateTimes[i & 3].toIso8601String().isNotEmpty,
    ),
    BudgetCase(
      name: 'write a duration',
      budget: 3.5,
      subject: (i) => parsedDurations[i & 3].toString().isNotEmpty,
      yardstick: (i) => durations[i & 3].toString().isNotEmpty,
    ),
    BudgetCase(
      name: 'write an offset date-time',
      budget: 3.7,
      subject: (i) => parsedOffsets[i & 3].toString().isNotEmpty,
      yardstick: (i) => parsedDateTimes[i & 3].toIso8601String().isNotEmpty,
    ),
    BudgetCase(
      name: 'compare offset date-times',
      budget: 0.33,
      subject: (i) => parsedOffsets[i & 3].compareTo(parsedOffsets[0]) <= 0,
      yardstick: (i) => parsedDateTimes[i & 3].compareTo(parsedDateTimes[0]) <= 0,
    ),
  ];
}

/// Reads the next of the four [texts] with [read].
bool Function(int i) _reading(List<String> texts, bool Function(String text) read) =>
    (i) => read(texts[i & 3]);

/// Reads the next of the four [texts] with [DateTime.tryParse], the yardstick.
bool Function(int i) _dateTime(List<String> texts) => _reading(texts, (text) => DateTime.tryParse(text) != null);
