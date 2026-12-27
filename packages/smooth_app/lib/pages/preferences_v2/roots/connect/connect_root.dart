import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:foodscan/generic_lib/dialogs/smooth_alert_dialog.dart';
import 'package:foodscan/l10n/app_localizations.dart';
import 'package:foodscan/pages/preferences_v2/cards/preference_card.dart';
import 'package:foodscan/pages/preferences_v2/roots/connect/send_email_dialog.dart';
import 'package:foodscan/pages/preferences_v2/roots/preferences_root.dart';
import 'package:foodscan/pages/preferences_v2/tiles/preference_tile.dart';
import 'package:foodscan/resources/app_icons.dart' as icons;
import 'package:foodscan/services/smooth_services.dart';
import 'package:package_info_plus/package_info_plus.dart';

class ConnectRoot extends PreferencesRoot {
  const ConnectRoot({required super.title});

  @override
  List<PreferenceCard> getCards(BuildContext context) {
    final AppLocalizations appLocalizations = AppLocalizations.of(context);

    return <PreferenceCard>[
      PreferenceCard(
        title: appLocalizations.preferences_connect_improve_app_title,
        tiles: <PreferenceTile>[
          _buildDebugInfoTile(context, appLocalizations),
          _buildFeedbackTile(context, appLocalizations),
        ],
      ),
    ];
  }

  // Improve App section
  PreferenceTile _buildDebugInfoTile(
    BuildContext context,
    AppLocalizations appLocalizations,
  ) {
    return PreferenceTile(
      icon: const icons.Debug(),
      title: appLocalizations.preferences_connect_debug_info_title,
      subtitleText: appLocalizations.preferences_connect_debug_info_subtitle,
      onTap: _openDebugLogDialog(context, appLocalizations),
    );
  }

  PreferenceTile _buildFeedbackTile(
    BuildContext context,
    AppLocalizations appLocalizations,
  ) {
    return PreferenceTile(
      icon: const icons.Feedback(),
      title: appLocalizations.preferences_connect_feedback_title,
      subtitleText: appLocalizations.preferences_connect_feedback_subtitle,
      onTap: () async {
        final String emailBody = await _emailBody(appLocalizations);

        if (!context.mounted) {
          return;
        }

        await _sendEmail(
          context: context,
          recipient: 'mobile@openfoodfacts.org',
          appLocalizations: appLocalizations,
          body: emailBody,
          subject:
              '${appLocalizations.help_with_openfoodfacts} (Feedback on the FoodScan app)',
        );
      },
    );
  }

  Future<void> Function() _openDebugLogDialog(
    BuildContext context,
    AppLocalizations appLocalizations,
  ) => () async {
    final bool? includeLogs = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return SmoothAlertDialog(
          title: appLocalizations.support_via_email_include_logs_dialog_title,
          body: Text(
            appLocalizations.support_via_email_include_logs_dialog_body,
          ),
          close: true,
          positiveAction: SmoothActionButton(
            text: appLocalizations.yes,
            onPressed: () => Navigator.of(context).pop(true),
          ),
          negativeAction: SmoothActionButton(
            text: appLocalizations.no,
            onPressed: () => Navigator.of(context).pop(false),
          ),
        );
      },
    );

    if (includeLogs == null) {
      return;
    }

    final String emailBody = await _emailBody(appLocalizations);

    if (!context.mounted) {
      return;
    }

    await _sendEmail(
      context: context,
      recipient: 'mobile@openfoodfacts.org',
      appLocalizations: appLocalizations,
      body: emailBody,
      subject:
          '${appLocalizations.help_with_openfoodfacts} (Help with FoodScan)',
      attachmentPaths: includeLogs == true ? Logs.logFilesPaths : null,
    );
  };

  Future<void> _sendEmail({
    required final BuildContext context,
    required final String recipient,
    required final AppLocalizations appLocalizations,
    final String body = '',
    final String subject = '',
    final List<String>? attachmentPaths,
  }) async {
    final Email email = Email(
      body: body,
      subject: subject,
      recipients: <String>[recipient],
      attachmentPaths: attachmentPaths,
    );

    try {
      await FlutterEmailSender.send(email);
    } on PlatformException catch (e) {
      if (e.code != 'not_available') {
        return;
      }
      // No email client installed on the device
      if (!context.mounted) {
        return;
      }
      await showDialog<void>(
        context: context,
        builder: (BuildContext context) => ScaffoldMessenger(
          child: Builder(
            builder: (BuildContext context) =>
                SendEmailDialog(recipient: recipient),
          ),
        ),
      );
    }
  }

  Future<String> _emailBody(AppLocalizations appLocalizations) async {
    final StringBuffer buffer = StringBuffer('\n\n----\n');
    final BaseDeviceInfo deviceInfo = await DeviceInfoPlugin().deviceInfo;
    final String deviceText;

    if (deviceInfo is AndroidDeviceInfo) {
      deviceText = appLocalizations.contact_form_body_android(
        deviceInfo.version.sdkInt,
        deviceInfo.version.release,
        deviceInfo.model,
        deviceInfo.product,
        deviceInfo.device,
        deviceInfo.brand,
      );
    } else if (deviceInfo is IosDeviceInfo) {
      deviceText = appLocalizations.contact_form_body_ios(
        deviceInfo.systemVersion,
        deviceInfo.model,
        deviceInfo.localizedModel,
      );
    } else {
      deviceText = '';
    }

    final PackageInfo packageInfo = await PackageInfo.fromPlatform();

    buffer.writeln(
      appLocalizations.contact_form_body(
        deviceText,
        packageInfo.version,
        packageInfo.buildNumber,
        packageInfo.packageName,
      ),
    );

    return buffer.toString();
  }
}
