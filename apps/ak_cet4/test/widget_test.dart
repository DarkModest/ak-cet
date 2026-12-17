import 'package:flutter_test/flutter_test.dart';

import 'package:ak_cet4/adapters/assets/flutter_paper_asset_source.dart';
import 'package:ak_cet4/adapters/memory/in_memory_ports.dart';
import 'package:ak_cet4/app/ak_cet4_app.dart';
import 'package:ak_cet4/app/ak_cet4_controller.dart';

void main() {
  testWidgets('AkCet4App renders library empty/loading state without crashing',
      (WidgetTester tester) async {
    final AkCet4Controller controller = AkCet4Controller(
      FlutterPaperAssetSource(),
      InMemoryAppStoragePort(),
      InMemoryBiliAudioFetcherPort(),
      InMemoryAudioEnginePort(),
      InMemoryExportPort(),
      enableTicker: false,
    );

    await tester.pumpWidget(AkCet4App(controller: controller));
    expect(find.text('AK CET'), findsOneWidget);
    controller.dispose();
  });

  testWidgets('default widget test timeout is capped at 45s',
      (WidgetTester tester) async {
    final TestWidgetsFlutterBinding binding =
        TestWidgetsFlutterBinding.ensureInitialized();
    expect(binding, isA<AutomatedTestWidgetsFlutterBinding>());
    expect(
      (binding as AutomatedTestWidgetsFlutterBinding).defaultTestTimeout,
      const Timeout(Duration(seconds: 45)),
    );
  });
}
