import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const privacyPage = 'https://tickpocket.com/privacy';
const termsPage = 'https://tickpocket.com/terms';
const supportPage = 'https://tickpocket.com/support';

/// Opens a page of the website in the browser.
Future<void> openPage(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
  } on Exception catch (e) {
    debugPrint('Could not open $url: $e');
  }
  if (!opened) {
    messenger.showSnackBar(
      SnackBar(content: Text("Couldn't open it. Visit ${Uri.parse(url).host}")),
    );
  }
}
