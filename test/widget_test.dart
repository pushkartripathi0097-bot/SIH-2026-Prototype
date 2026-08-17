import 'package:flutter_test/flutter_test.dart';

import 'package:scholar_setu/main.dart';

void main() {
  testWidgets('loads the scholarship dashboard', (WidgetTester tester) async {
    await tester.pumpWidget(const ScholarshipApp());

    expect(find.text('ScholarSetu'), findsOneWidget);
    expect(find.text('Matched for you'), findsOneWidget);
    expect(find.text('Central Sector Scholarship'), findsOneWidget);
  });
}
