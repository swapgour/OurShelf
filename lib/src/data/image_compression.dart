import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Re-encodes [bytes] as a (usually smaller) JPEG if it's over [maxBytes],
/// first by lowering JPEG quality, then — if that alone isn't enough — by
/// also shrinking the resolution, stopping once it's under the cap or the
/// image is down to [minWidth] (a point still perfectly legible for a
/// receipt/bill photo, just not worth shrinking further). Runs on a
/// background isolate via [compute] since decoding/re-encoding a full-res
/// phone photo is real CPU work that would otherwise jank the UI thread.
/// Returns the original [bytes] unchanged if it's already small enough, if
/// it can't be decoded as an image, or if even the smallest attempt is
/// still over the cap (the caller's existing "too large" error is the
/// right fallback at that point, not a worse-looking image).
Future<Uint8List> compressImageIfNeeded(Uint8List bytes, int maxBytes) {
  if (bytes.lengthInBytes <= maxBytes) return Future.value(bytes);
  return compute(_compress, (bytes, maxBytes));
}

Uint8List _compress((Uint8List, int) args) {
  final (bytes, maxBytes) = args;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return bytes;

  const minWidth = 480;
  var image = decoded;
  Uint8List best = bytes;

  while (true) {
    for (final quality in [80, 65, 50, 35]) {
      final encoded = Uint8List.fromList(img.encodeJpg(image, quality: quality));
      if (encoded.lengthInBytes < best.lengthInBytes) best = encoded;
      if (encoded.lengthInBytes <= maxBytes) return encoded;
    }
    if (image.width <= minWidth) break;
    image = img.copyResize(image, width: (image.width * 0.75).round());
  }
  return best;
}
