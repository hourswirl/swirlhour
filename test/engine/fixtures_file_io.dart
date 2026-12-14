import 'dart:io';

/// The fixture file's text (tests run from the package root).
String? readFixturesFile() => File('docs/prototype/fixtures.json').readAsStringSync();
