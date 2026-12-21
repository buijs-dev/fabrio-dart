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

// The paths that GeneratedFormatter meets, on every platform: `/` on Linux and macOS, `\` on Windows. Not exported by
// the package; apart so that a test can give the paths of another platform.

/// The `dart` command of the running executable [executable]: itself when it is the `dart` of an SDK, `dart` or
/// `dart.exe`; else, for a compiled generator, the `dart` on the PATH.
String sdkDart(String executable) {
  final name = executable.split(RegExp(r'[/\\]')).last;
  return name == 'dart' || name == 'dart.exe' ? executable : 'dart';
}

/// [message] of `dart format` on the files `<index>.dart` in the temporary [directory], with each one named by its path
/// in [paths] instead. The path is found by the unique name of the directory, whatever comes before it: the message
/// may spell the same directory otherwise, such as `/private/var` for `/var` on macOS, or `RUNNER~1` on Windows.
String namedAfterGenerated(String message, String directory, List<String> paths) {
  final name = directory.split(RegExp(r'[/\\]')).lastWhere((segment) => segment.isNotEmpty);
  return message.replaceAllMapped(
    RegExp('[^\\s\'"]*${RegExp.escape(name)}[/\\\\](\\d+)\\.dart'),
    (match) => paths[int.parse(match[1]!)],
  );
}
