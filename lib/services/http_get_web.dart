// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

Future<String?> platformHttpGet(String url) async {
  try {
    return await html.HttpRequest.getString(url);
  } catch (_) {
    return null;
  }
}
