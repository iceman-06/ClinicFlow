import 'dart:convert';
import 'dart:io';

Future<String?> platformHttpGet(String url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set('User-Agent', 'ClinicFlow/1.0');
    request.headers.set('Accept', 'application/json');
    final response = await request.close();
    if (response.statusCode != 200) return null;
    return await response.transform(utf8.decoder).join();
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}
