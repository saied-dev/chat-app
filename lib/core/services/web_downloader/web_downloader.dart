import 'dart:typed_data';

import 'web_downloader_stub.dart' if (dart.library.html) 'web_downloader_web.dart' as impl;

void saveBytesAsFile(Uint8List bytes, String fileName, {String? mimeType}) {
  impl.saveBytesAsFile(bytes, fileName, mimeType: mimeType);
}
