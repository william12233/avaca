import 'package:avaca/components/website_verification_dialog.dart';
import 'package:avaca/l10n/app_localizations.dart';
import 'package:avaca/services/website_verification.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'keeps the verification dialog open until the website accepts the session',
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
                      testSession: (session) async =>
                          session.cookieHeader == 'age=confirmed'
                          ? session
                          : null,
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

      await tester.enterText(find.byType(TextField), 'age=invalid');
      await tester.tap(find.text('Continue after verification'));
      await tester.pumpAndSettle();
      expect(find.text('FC2DB · Verification required'), findsOneWidget);
      expect(result, isNull);

      await tester.enterText(find.byType(TextField), 'Cookie: age=confirmed');
      await tester.tap(find.text('Continue after verification'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(result?.cookieHeader, 'age=confirmed');
    },
  );
}
