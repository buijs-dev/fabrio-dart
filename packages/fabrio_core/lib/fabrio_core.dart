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

/// The runtime of the code that Fabrio generates for a client: JSON decoding, the scalars of the contract, the
/// equality of collections and the rules of fields. Pure Dart.
library;

export 'src/decimal.dart' show Decimal;
export 'src/equality.dart' show DeepEquality;
export 'src/email.dart' show Email;
export 'src/frozen.dart' show FrozenBytes, FrozenJson, FrozenList, FrozenMap;
export 'src/json.dart' show Json, JsonDecodeException;
export 'src/temporal/instant.dart' show Instant;
export 'src/temporal/iso_duration.dart' show IsoDuration;
export 'src/temporal/local_date.dart' show LocalDate;
export 'src/temporal/local_date_time.dart' show LocalDateTime;
export 'src/temporal/local_time.dart' show LocalTime;
export 'src/temporal/offset_date_time.dart' show OffsetDateTime;
export 'src/temporal/period.dart' show Period;
export 'src/temporal/zoned_date_time.dart' show ZonedDateTime;
export 'src/ui_field.dart'
    show
        UiFieldError,
        UiFieldErrorCode,
        UiFieldErrorFormat,
        UiFieldErrorMaxItems,
        UiFieldErrorMaxLength,
        UiFieldErrorMaximum,
        UiFieldErrorMinItems,
        UiFieldErrorMinLength,
        UiFieldErrorMinimum,
        UiFieldErrorPattern,
        UiFieldErrorRequired,
        UiFieldFormat,
        UiFieldValidation;
export 'src/uuid.dart' show Uuid;
