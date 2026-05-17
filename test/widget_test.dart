import 'package:flutter_test/flutter_test.dart';
import 'package:snap_edits/main.dart';

void main() {
  testWidgets('SnapEdit opens on branded splash', (tester) async {
    await tester.pumpWidget(const SnapEditApp());

    expect(find.text('SnapEdit'), findsOneWidget);
    expect(find.text('CREATIVE STUDIO'), findsOneWidget);
  });
}
