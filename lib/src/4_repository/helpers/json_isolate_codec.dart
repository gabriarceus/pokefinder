import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

/// Byte-length threshold above which JSON decoding is offloaded to a background
/// isolate to keep the UI isolate responsive without adding isolate-spawn
/// overhead to small payloads.
const kJsonIsolateThresholdBytes = 32 * 1024;

/// Decodes [source] as JSON, offloading payloads at or above
/// [kJsonIsolateThresholdBytes] to a worker isolate via [Isolate.run].
FutureOr<Object?> decodeJsonInBackground(String source) {
  if (source.length < kJsonIsolateThresholdBytes) {
    return jsonDecode(source);
  }
  return Isolate.run(() => jsonDecode(source));
}
