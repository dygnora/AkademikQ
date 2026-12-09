import 'package:akademikq/core/utils/formatters.dart';
import 'package:akademikq/core/validators/app_validators.dart';
import 'package:akademikq/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Shows configuration message when Supabase env is missing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: AkademikQApp(initError: 'Test config error'),
      ),
    );

    expect(find.text('Konfigurasi Supabase Diperlukan'), findsOneWidget);
    expect(find.text('Test config error'), findsOneWidget);
  });

  group('AppValidators', () {
    test('validates GPA range 0.00 - 4.00', () {
      expect(AppValidators.gpa(''), isNotNull);
      expect(AppValidators.gpa('-0.1'), isNotNull);
      expect(AppValidators.gpa('4.01'), isNotNull);
      expect(AppValidators.gpa('3.75'), isNull);
      expect(AppValidators.gpa('3,50'), isNull);
    });

    test('validates attendance score range 0 - 100', () {
      expect(AppValidators.attendanceScore(''), isNotNull);
      expect(AppValidators.attendanceScore('-1'), isNotNull);
      expect(AppValidators.attendanceScore('100.5'), isNotNull);
      expect(AppValidators.attendanceScore('92.5'), isNull);
    });
  });

  test('AppFormatters.normalizeCourseName collapses spaces and lowercases', () {
    expect(
      AppFormatters.normalizeCourseName('  Bahasa   Inggris 1  '),
      'bahasa inggris 1',
    );
  });
}
