import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:screenflow/main.dart';

void main() {
  testWidgets('ScreenFlow dashboard renders', (tester) async {
    await tester.pumpWidget(const ScreenFlowApp());

    expect(find.text('SCREENFLOW'), findsOneWidget);
    expect(find.text('Your screen,'), findsOneWidget);
    expect(find.text('your story.'), findsOneWidget);
  });
}
