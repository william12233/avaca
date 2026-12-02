import 'package:avaca/components/website_verification_dialog.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/services/website_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'unsupported devices show a message without external browser or Cookie fields',
    (tester) async {
      WebsiteSession? result;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showWebsiteVerificationDialog(
                    context,
                    WebsiteVerification(
                      site: WebsiteVerificationSite.fc2db,
                      uri: Uri.https('fc2db.net', '/actress/3/'),
                      testSession: (_) async =>
                          fail('No session was supplied.'),
                    ),
                    embedded: false,
                  );
                },
                child: const Text('Start'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();
      expect(find.text('FC2DB · Verification required'), findsOneWidget);

      expect(find.byType(TextField), findsNothing);
      expect(find.byIcon(Icons.open_in_new), findsNothing);
      expect(
        find.text(
          'This device could not open the in-app browser. Return to scraping.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(result, isNull);
    },
  );
}
