import 'dart:typed_data';

/// Browser downloads only exist on the web; callers hide the option elsewhere.
void downloadFile(Uint8List bytes, String fileName, String mimeType) {
  throw UnsupportedError('Downloads are available in the web app only');
}
