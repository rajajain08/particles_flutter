import 'package:url_launcher/url_launcher.dart';

/// Where the package lives.
abstract final class Links {
  static final pubDev = Uri.parse('https://pub.dev/packages/particles_flutter');
  static final gitHub =
      Uri.parse('https://github.com/rajajain08/particles_flutter');

  static const install = 'flutter pub add particles_flutter';

  static Future<void> open(Uri url) =>
      launchUrl(url, mode: LaunchMode.externalApplication);
}
