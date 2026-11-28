import 'dart:math';
import 'dart:ui' as ui;
import 'package:flame/cache.dart';

/// Shared non-blocking batched image cache for all Flame world components.
/// Loads essential first-frame assets immediately, then streams remaining
/// 10-frame animations & Sv.1-5 patches in small batches so Web browsers never throttle.
class VillageAssetCache {
  final Images _images;
  final Map<String, ui.Image> _loaded = {};
  final Set<String> _inFlight = {};

  VillageAssetCache(this._images) {
    _images.prefix = '';
  }

  ui.Image? get(String key) => _loaded[key];

  bool has(String key) => _loaded.containsKey(key);

  Future<ui.Image?> load(String key) async {
    if (_loaded.containsKey(key)) return _loaded[key];
    if (_inFlight.contains(key)) return null;
    _inFlight.add(key);
    try {
      final im = await _images.load('assets/pixar3d/$key.webp');
      _loaded[key] = im;
      return im;
    } catch (_) {
      return null;
    } finally {
      _inFlight.remove(key);
    }
  }

  Future<void> loadBatched(List<String> keys, {int batchSize = 6}) async {
    for (int i = 0; i < keys.length; i += batchSize) {
      final end = min(i + batchSize, keys.length);
      await Future.wait(keys.sublist(i, end).map(load));
    }
  }
}
