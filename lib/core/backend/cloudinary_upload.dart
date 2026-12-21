import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'backend_client.dart';

/// Uploads [file] with the signature the Worker returned from `/media/sign` and returns the asset's
/// unsigned locator, which is what documents store (see [unsignedLocator]). A 4xx from Cloudinary is not the person's connection or login, so only 5xx
/// carries a status code (which the error mapper turns into "server problem").
Future<String> uploadSigned(Map<String, dynamic> signed, File file) async {
  final upload =
      http.MultipartRequest('POST', Uri.parse(signed['uploadUrl'] as String))
        ..fields.addAll(Map<String, String>.from(signed['fields'] as Map))
        ..files.add(await http.MultipartFile.fromPath('file', file.path));
  final res = await http.Response.fromStream(await upload.send());
  if (res.statusCode != 200) {
    throw BackendException(
      'Upload failed (${res.statusCode})',
      statusCode: res.statusCode >= 500 ? res.statusCode : null,
    );
  }
  return unsignedLocator(
    (jsonDecode(res.body) as Map<String, dynamic>)['secure_url'] as String,
  );
}

/// Media is private (Cloudinary `authenticated` delivery), so the URL Cloudinary returns after an upload
/// carries a signature (`/s--…--/`) that would let anyone holding it see the original file. Documents keep the
/// URL without it: it names the asset but shows nothing. Viewable URLs come from the Worker (`MediaUrlSigner`).
String unsignedLocator(String url) =>
    url.replaceFirst(RegExp(r'/s--[A-Za-z0-9_-]+--/'), '/');
