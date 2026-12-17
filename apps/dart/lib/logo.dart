import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:mime/mime.dart';

Future<({String id, List<int>? logo})> parseLogoUpload(
  HttpRequest request,
) async {
  final contentType = request.headers.contentType;
  final boundary = contentType?.parameters['boundary'];
  if (contentType?.mimeType != 'multipart/form-data' ||
      boundary == null ||
      boundary.length > 200 ||
      request.contentLength > 300 * 1024) {
    throw const FormatException('Invalid multipart upload');
  }
  var total = 0;
  String id = '';
  List<int>? logo;
  await for (final part in request.cast<List<int>>().transform(
    MimeMultipartTransformer(boundary),
  )) {
    final disposition = part.headers['content-disposition'] ?? '';
    final field = RegExp(r'name="([^"]+)"').firstMatch(disposition)?.group(1);
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in part) {
      total += chunk.length;
      if (total > 300 * 1024) throw const HttpException('Upload too large');
      bytes.add(chunk);
    }
    if (field == 'id') {
      id = utf8.decode(bytes.takeBytes());
      if (id.length > 128) throw const FormatException('Invalid id');
    } else if (field == 'logo') {
      logo = bytes.takeBytes();
      if (logo.length > 256 * 1024) throw const HttpException('Logo too large');
      final mime = part.headers['content-type']?.split(';').first.trim();
      if (mime == null ||
          !{'image/png', 'image/jpeg', 'image/webp'}.contains(mime)) {
        throw const FormatException('Unsupported image type');
      }
      if (logo.isNotEmpty) {
        final input = Uint8List.fromList(logo);
        logo = await Isolate.run<List<int>?>(() => normalizeLogo(input, mime));
      }
    }
  }
  return (id: id, logo: logo);
}

List<int>? normalizeLogo(Uint8List bytes, String mime) {
  try {
    final png =
        bytes.length >= 8 &&
        bytes.sublist(0, 8).toString() == '[137, 80, 78, 71, 13, 10, 26, 10]';
    final jpeg =
        bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255;
    final webp =
        bytes.length >= 12 &&
        bytes[0] == 82 &&
        bytes[1] == 73 &&
        bytes[2] == 70 &&
        bytes[3] == 70 &&
        bytes[8] == 87 &&
        bytes[9] == 69 &&
        bytes[10] == 66 &&
        bytes[11] == 80;
    if ((mime == 'image/png' && !png) ||
        (mime == 'image/jpeg' && !jpeg) ||
        (mime == 'image/webp' && !webp))
      return null;
    final decoder = image.findDecoderForData(bytes);
    final info = decoder?.startDecode(bytes);
    if (info == null ||
        info.width <= 0 ||
        info.height <= 0 ||
        info.width * info.height > 4_000_000 ||
        info.numFrames != 1)
      return null;
    final decoded = decoder!.decodeFrame(0);
    if (decoded == null) return null;
    final resized = decoded.width > 640 || decoded.height > 320
        ? image.copyResize(
            decoded,
            width: 640,
            height: 320,
            maintainAspect: true,
          )
        : image.bakeOrientation(decoded);
    final encoded = image.encodeWebP(resized, lossless: false, quality: 85);
    return encoded.length <= 256 * 1024 ? encoded : null;
  } catch (_) {
    return null;
  }
}
