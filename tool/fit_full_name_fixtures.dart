// Prints the real `UserProfileDocument.fitFullName()` results for long
// Google display names as JSON, so the Firestore rules emulator test
// (test/firestore_rules/users_rules.test.mjs) checks the values the app
// would actually store, without reimplementing the function.
//
// Run: dart run tool/fit_full_name_fixtures.dart
import 'dart:convert';
import 'dart:io';

import 'package:nutrivision_capstone_project/features/auth/data/models/user_profile_document.dart';

void main() {
  final inputs = <String, String>{
    'latin_150': 'a' * 150,
    'google_long': 'Maya ${'Long' * 40}',
    'arabic_long': 'مريم ' * 40,
    'emoji_boundary': '${'a' * 99}😀 tail',
    'trailing_spaces': '${'a' * 95}${' ' * 10}${'b' * 10}',
  };
  final fixtures = {
    for (final entry in inputs.entries)
      entry.key: {
        'input': entry.value,
        'fitted': UserProfileDocument.fitFullName(entry.value),
      },
  };
  stdout.writeln(jsonEncode(fixtures));
}
