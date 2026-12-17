import "dart:io";

import "package:amped_media_source/amped_media_source.dart";
import "package:url_launcher/url_launcher.dart";

export "package:amped_media_source/amped_media_source.dart"
    show
        BrowserOpener,
        BrowserSignInException,
        OAuthTokens,
        PkceSignIn,
        pollSignIn;

/// The system's default browser. On a phone or tablet, a browser sheet over
/// the app: leaving the app would suspend it, with the sign-in it is waiting
/// to hear back about.
Future<void> openInSystemBrowser(Uri url) async {
  final mode = Platform.isIOS || Platform.isAndroid
      ? LaunchMode.inAppBrowserView
      : LaunchMode.externalApplication;
  if (!await launchUrl(url, mode: mode)) {
    throw const BrowserSignInException.problem(
      SourceProblem.cannotOpenBrowser,
    );
  }
}
