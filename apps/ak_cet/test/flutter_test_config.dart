import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // testWidgets passes `timeout ?? binding.defaultTestTimeout` (10m) to `test()`,
  // bypassing `--timeout` CLI flags and `dart_test.yaml`.
  final TestWidgetsFlutterBinding binding =
      TestWidgetsFlutterBinding.ensureInitialized();
  if (binding is AutomatedTestWidgetsFlutterBinding) {
    binding.defaultTestTimeout = const Timeout(Duration(seconds: 45));
  }
  await testMain();
}
