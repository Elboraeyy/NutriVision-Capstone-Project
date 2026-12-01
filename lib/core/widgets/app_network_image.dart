import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Remote photo (recipe or meal) with an immediate [placeholder], an
/// on-demand load, and a [fallback] for missing or broken URLs.
///
/// - The image starts loading only when it is within about half a screen of
///   the visible area of the nearest scrollable, so long lists do not fetch
///   every photo up front.
/// - Each URL is downloaded once per app session ([NetworkImageBytesCache])
///   and shared by every screen and size that shows it.
/// - It is decoded close to its on-screen size ([decodeWidthFor]) instead of
///   at the original resolution, which keeps decoding fast and lets Flutter's
///   image cache hold more photos.
class AppNetworkImage extends StatefulWidget {
  const AppNetworkImage({
    super.key,
    required this.url,
    required this.placeholder,
    required this.fallback,
    this.fit = BoxFit.cover,
  });

  final String url;

  /// Shown while the photo is not yet decoded.
  final Widget placeholder;

  /// Shown when [url] is not an http(s) URL or the photo cannot be loaded.
  final Widget fallback;
  final BoxFit fit;

  /// Decode width in physical pixels for a box of [width] × [height] logical
  /// pixels.
  ///
  /// The box is usually filled with [BoxFit.cover], so the height is padded
  /// for landscape photos (up to 3:2) to stay sharp. Widths are rounded up to
  /// 256 px steps so nearby sizes share one decoded image, and capped at
  /// 1536 px.
  static int decodeWidthFor(double width, double height, double pixelRatio) {
    final w = width.isFinite ? width : 0.0;
    final h = height.isFinite ? height : 0.0;
    final logical = math.max(w, h * 1.5);
    final physical = (logical * pixelRatio).ceil();
    final stepped = ((physical + 255) ~/ 256) * 256;
    return stepped.clamp(256, 1536);
  }

  /// The provider used for [url] at [decodeWidth]; exposed for tests.
  static ImageProvider providerFor(String url, int decodeWidth) {
    final ImageProvider source = kIsWeb
        ? NetworkImage(url)
        : CachedNetworkImageProvider(url);
    return ResizeImage(
      source,
      width: decodeWidth,
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    );
  }

  @override
  State<AppNetworkImage> createState() => _AppNetworkImageState();
}

class _AppNetworkImageState extends State<AppNetworkImage> {
  ScrollPosition? _position;
  bool _inView = false;

  bool get _isRemote =>
      widget.url.startsWith('http://') || widget.url.startsWith('https://');

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_inView || !_isRemote) return;
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null) {
      _inView = true;
      return;
    }
    if (!identical(position, _position)) {
      _position?.removeListener(_checkVisibility);
      _position = position..addListener(_checkVisibility);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisibility());
  }

  void _checkVisibility() {
    if (!mounted || _inView) return;
    final box = context.findRenderObject();
    final viewport = _position == null
        ? null
        : Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox ||
        viewport is! RenderBox ||
        !box.attached ||
        !box.hasSize ||
        !viewport.hasSize) {
      return;
    }
    final visible = viewport.localToGlobal(Offset.zero) & viewport.size;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final margin = visible.shortestSide * .5;
    if (rect.overlaps(visible.inflate(margin))) {
      _position?.removeListener(_checkVisibility);
      _position = null;
      setState(() => _inView = true);
    }
  }

  @override
  void dispose() {
    _position?.removeListener(_checkVisibility);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isRemote) return widget.fallback;
    if (!_inView) return widget.placeholder;
    return LayoutBuilder(
      builder: (context, constraints) {
        final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
        final provider = AppNetworkImage.providerFor(
          widget.url,
          AppNetworkImage.decodeWidthFor(
            constraints.maxWidth,
            constraints.maxHeight,
            ratio,
          ),
        );
        return Image(
          image: provider,
          fit: widget.fit,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
              frame == null && !wasSynchronouslyLoaded
              ? widget.placeholder
              : child,
          errorBuilder: (context, error, stackTrace) {
            // Let a later visit retry instead of keeping the failure cached.
            scheduleMicrotask(provider.evict);
            return widget.fallback;
          },
        );
      },
    );
  }
}

/// Session-wide store of downloaded image bytes, keyed by URL.
///
/// Concurrent requests for one URL share a single download. Bytes are kept
/// (least recently used evicted first) up to [maxBytes], so the same photo is
/// not downloaded again when it is shown at another size or screen.
class NetworkImageBytesCache {
  NetworkImageBytesCache({
    this.maxBytes = 48 * 1024 * 1024,
    Future<Uint8List> Function(String url)? fetcher,
  }) : _fetcher = fetcher ?? _httpGet;

  /// Shared cache used by [CachedNetworkImageProvider].
  static NetworkImageBytesCache instance = NetworkImageBytesCache();

  final int maxBytes;
  final Future<Uint8List> Function(String url) _fetcher;
  final LinkedHashMap<String, Uint8List> _entries =
      LinkedHashMap<String, Uint8List>();
  final Map<String, Future<Uint8List>> _pending = {};
  int _sizeBytes = 0;

  /// Number of network downloads started; for tests and diagnostics.
  int get downloadCount => _downloadCount;
  int _downloadCount = 0;

  bool contains(String url) => _entries.containsKey(url);

  Future<Uint8List> load(String url) {
    final cached = _entries.remove(url);
    if (cached != null) {
      _entries[url] = cached; // Mark as most recently used.
      return Future<Uint8List>.value(cached);
    }
    // A block body: returning the removed future from this callback would
    // make the download wait on itself.
    return _pending[url] ??= _download(url).whenComplete(() {
      _pending.remove(url);
    });
  }

  Future<Uint8List> _download(String url) async {
    _downloadCount++;
    final bytes = await _fetcher(url);
    if (bytes.lengthInBytes <= maxBytes) {
      _entries[url] = bytes;
      _sizeBytes += bytes.lengthInBytes;
      while (_sizeBytes > maxBytes && _entries.isNotEmpty) {
        final oldest = _entries.keys.first;
        _sizeBytes -= _entries.remove(oldest)!.lengthInBytes;
      }
    }
    return bytes;
  }

  void clear() {
    _entries.clear();
    _sizeBytes = 0;
  }

  static final HttpClient _client = HttpClient()..autoUncompress = false;

  static Future<Uint8List> _httpGet(String url) async {
    final uri = Uri.parse(url);
    final request = await _client.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>().catchError((_) {});
      throw NetworkImageLoadException(
        statusCode: response.statusCode,
        uri: uri,
      );
    }
    final bytes = await consolidateHttpClientResponseBytes(response);
    if (bytes.lengthInBytes == 0) {
      throw Exception('Image at $uri is empty.');
    }
    return bytes;
  }
}

/// [ImageProvider] that reads bytes through [NetworkImageBytesCache], so the
/// same URL decoded at different sizes is downloaded only once.
@immutable
class CachedNetworkImageProvider
    extends ImageProvider<CachedNetworkImageProvider> {
  const CachedNetworkImageProvider(this.url, {this.cache});

  final String url;

  /// Defaults to [NetworkImageBytesCache.instance].
  final NetworkImageBytesCache? cache;

  @override
  Future<CachedNetworkImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) => SynchronousFuture<CachedNetworkImageProvider>(this);

  @override
  ImageStreamCompleter loadImage(
    CachedNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _load(decode),
    scale: 1.0,
    debugLabel: url,
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final bytes = await (cache ?? NetworkImageBytesCache.instance).load(url);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) =>
      other is CachedNetworkImageProvider &&
      other.url == url &&
      identical(other.cache, cache);

  @override
  int get hashCode => Object.hash(url, cache);

  @override
  String toString() => 'CachedNetworkImageProvider("$url")';
}
