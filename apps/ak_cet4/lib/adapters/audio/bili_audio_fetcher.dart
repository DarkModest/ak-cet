import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cet_core/cet_core.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Fetches and caches Bilibili listening audio tracks with WBI signing,
/// 3-tier stream URL fallback, and atomic `.part` HTTP Range resume.
final class BiliAudioFetcher implements BiliAudioFetcherPort {
  BiliAudioFetcher({
    Dio? dio,
    Future<Directory> Function()? cacheDirectoryProvider,
    @visibleForTesting List<String>? allowedAudioHostSuffixes,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 8),
               receiveTimeout: const Duration(seconds: 30),
             ),
           ),
       _cacheDirectoryProvider =
           cacheDirectoryProvider ?? getApplicationCacheDirectory,
       _allowedAudioHostSuffixes = List<String>.unmodifiable(
         (allowedAudioHostSuffixes ?? defaultAllowedAudioHostSuffixes).map(
           (String host) => host.toLowerCase(),
         ),
       );

  /// Trusted HTTPS domain suffixes for audio stream downloads and cookies.
  static const List<String> defaultAllowedAudioHostSuffixes = <String>[
    'bilibili.com',
    'bilivideo.com',
    'bilivideo.cn',
    'bilivideo.net',
    'hdslb.com',
    'acgvideo.com',
  ];

  static const int _maxAudioRedirects = 5;
  static const int _headerInspectBytes = 64;

  static const String _desktopUserAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) '
      'AppleWebKit/537.36 (KHTML, like Gecko) '
      'Chrome/131.0.0.0 Safari/537.36';
  static const String _mobileUserAgent =
      'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) '
      'Version/17.0 Mobile/15E148 Safari/604.1';
  static const String _audioCacheFolderName = 'ak_cet4_audio';

  static const List<int> _mixinKeyEncTab = <int>[
    46,
    47,
    18,
    2,
    53,
    8,
    23,
    32,
    15,
    50,
    10,
    31,
    58,
    3,
    45,
    35,
    27,
    43,
    5,
    49,
    33,
    9,
    42,
    19,
    29,
    28,
    14,
    39,
    12,
    38,
    41,
    13,
    37,
    48,
    7,
    16,
    24,
    55,
    40,
    61,
    26,
    17,
    0,
    1,
    60,
    51,
    30,
    4,
    22,
    25,
    54,
    21,
    56,
    59,
    6,
    63,
    57,
    62,
    11,
    36,
    20,
    34,
    44,
    52,
  ];

  static final RegExp _bvidRe = RegExp(r'^BV[0-9A-Za-z]+$');
  static final RegExp _wbiFilterRe = RegExp(r"[!'()*]");
  static final RegExp _playinfoRe = RegExp(
    r'window\.__playinfo__\s*=\s*(\{.*?\})\s*</script>',
    dotAll: true,
  );
  static final RegExp _videoTagSrcRe = RegExp(
    r'''<video[^>]+src=["']([^"']+)["']''',
    caseSensitive: false,
  );
  static final RegExp _baseUrlJsonRe = RegExp(
    r'"base_?[Uu]rl"\s*:\s*"([^"]+)"',
  );

  final Dio _dio;
  final Future<Directory> Function() _cacheDirectoryProvider;
  final List<String> _allowedAudioHostSuffixes;
  final Map<String, Future<void>> _inFlightLocks = <String, Future<void>>{};

  /// Computes a deterministic Bilibili WBI-signed query string.
  static String signWbiParams(
    Map<String, String> params,
    String imgKey,
    String subKey, {
    int? wtsOverride,
  }) {
    final String raw = '$imgKey$subKey';
    final StringBuffer mixinBuf = StringBuffer();
    for (final int index in _mixinKeyEncTab) {
      if (index < raw.length) {
        mixinBuf.write(raw[index]);
      }
    }
    final String mixinFull = mixinBuf.toString();
    final String mixinKey = mixinFull.length >= 32
        ? mixinFull.substring(0, 32)
        : mixinFull;
    final int wts =
        wtsOverride ?? (DateTime.now().millisecondsSinceEpoch ~/ 1000);
    final Map<String, String> signed = <String, String>{
      ...params,
      'wts': '$wts',
    };
    final List<String> keys = signed.keys.toList()..sort();
    final String query = keys
        .map((String key) {
          final String value = signed[key]!.replaceAll(_wbiFilterRe, '');
          return '${Uri.encodeQueryComponent(key)}='
              '${Uri.encodeQueryComponent(value)}';
        })
        .join('&');
    final String wRid = md5.convert(utf8.encode('$query$mixinKey')).toString();
    return '$query&w_rid=$wRid';
  }

  static String _extractKey(String url) {
    final String fileName = url.split('/').last;
    return fileName.split('.').first;
  }

  Future<Directory> _audioCacheDirectory() async {
    final Directory root = await _cacheDirectoryProvider();
    return Directory(p.join(root.path, _audioCacheFolderName));
  }

  static void _validateTrack(String bvid, int page) {
    if (!_bvidRe.hasMatch(bvid)) {
      throw ArgumentError.value(
        bvid,
        'bvid',
        r'Expected a valid Bilibili bvid matching ^BV[0-9A-Za-z]+$',
      );
    }
    if (page <= 0) {
      throw ArgumentError.value(page, 'page', 'Page number must be positive');
    }
  }

  Uri _validateAudioUri(String rawUrl) {
    final Uri? uri = Uri.tryParse(rawUrl);
    if (uri == null || !isAllowedAudioUri(uri)) {
      throw StateError('Untrusted or non-HTTPS audio URL: $rawUrl');
    }
    return uri;
  }

  /// Whether [uri] uses HTTPS on `*.bilibili.com` with no embedded credentials.
  static bool _isBilibiliCookieHost(Uri uri) {
    if (uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    final String host = uri.host.toLowerCase();
    return host == 'bilibili.com' || host.endsWith('.bilibili.com');
  }

  /// Whether [uri] uses HTTPS on an allowed host with no embedded credentials.
  bool isAllowedAudioUri(Uri uri) {
    if (uri.scheme.toLowerCase() != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      return false;
    }
    final String host = uri.host.toLowerCase();
    for (final String suffix in _allowedAudioHostSuffixes) {
      if (host == suffix || host.endsWith('.$suffix')) {
        return true;
      }
    }
    return false;
  }

  Future<File> _finalFile(String bvid, int page) async {
    _validateTrack(bvid, page);
    final Directory dir = await _audioCacheDirectory();
    return File(p.join(dir.path, '${bvid}_p$page.m4a'));
  }

  @override
  Future<String?> cachedAudioPath(String bvid, int page) async {
    _validateTrack(bvid, page);
    final File file = await _finalFile(bvid, page);
    if (await file.exists() && await file.length() > 0) {
      return file.path;
    }
    return null;
  }

  @override
  Stream<AudioFetchEvent> fetchAudio(
    String bvid,
    int page, {
    String? sessData,
  }) {
    _validateTrack(bvid, page);
    final CancelToken cancelToken = CancelToken();
    late final StreamController<AudioFetchEvent> controller;
    bool cancelled = false;

    void emit(AudioFetchEvent event) {
      if (!cancelled && !controller.isClosed) {
        controller.add(event);
      }
    }

    controller = StreamController<AudioFetchEvent>(
      onCancel: () {
        cancelled = true;
        if (!cancelToken.isCancelled) {
          cancelToken.cancel('Audio fetch subscription cancelled');
        }
      },
    );

    unawaited(() async {
      try {
        await for (final AudioFetchEvent event in _fetchAudioImpl(
          bvid,
          page,
          sessData: sessData,
          cancelToken: cancelToken,
          isCancelled: () => cancelled || cancelToken.isCancelled,
        )) {
          if (cancelled || cancelToken.isCancelled) {
            break;
          }
          emit(event);
        }
      } catch (error, stackTrace) {
        if (!cancelled && !cancelToken.isCancelled && !controller.isClosed) {
          controller.addError(error, stackTrace);
        }
      } finally {
        if (!cancelToken.isCancelled) {
          cancelToken.cancel();
        }
        if (!controller.isClosed) {
          await controller.close();
        }
      }
    }());

    return controller.stream;
  }

  Stream<AudioFetchEvent> _fetchAudioImpl(
    String bvid,
    int page, {
    String? sessData,
    required CancelToken cancelToken,
    required bool Function() isCancelled,
  }) async* {
    final String? cached = await cachedAudioPath(bvid, page);
    if (cached != null) {
      yield AudioFetchCompleted(localPath: cached);
      return;
    }

    final String lockKey = '${bvid}_p$page';
    while (_inFlightLocks.containsKey(lockKey)) {
      if (isCancelled()) {
        return;
      }
      try {
        await _inFlightLocks[lockKey];
      } catch (_) {
        // Prior fetch failed; re-check cache or retry below.
      }
    }
    if (isCancelled()) {
      return;
    }

    final Completer<void> lock = Completer<void>();
    _inFlightLocks[lockKey] = lock.future;
    try {
      final String? cachedAfterLock = await cachedAudioPath(bvid, page);
      if (cachedAfterLock != null) {
        yield AudioFetchCompleted(localPath: cachedAfterLock);
        return;
      }

      final File finalFile = await _finalFile(bvid, page);
      await finalFile.parent.create(recursive: true);
      final File partFile = File('${finalFile.path}.part');
      final File partMetaFile = File('${partFile.path}.meta');
      final String referer = 'https://www.bilibili.com/video/$bvid?p=$page';

      yield const AudioFetchProgress(receivedBytes: 0);
      if (isCancelled()) {
        return;
      }

      final String cookie = await _buildCookieHeader(
        referer: referer,
        sessData: sessData,
        cancelToken: cancelToken,
      );
      if (isCancelled()) {
        return;
      }

      final List<String> errors = <String>[];
      final Set<String> attemptedUrls = <String>{};
      final List<Future<List<String>> Function()> tierResolvers =
          <Future<List<String>> Function()>[
            () => _resolveTier1Playinfo(
              bvid: bvid,
              page: page,
              referer: referer,
              cookie: cookie,
              cancelToken: cancelToken,
            ),
            () => _resolveTier2DesktopHtml(
              bvid: bvid,
              page: page,
              referer: referer,
              cookie: cookie,
              cancelToken: cancelToken,
            ),
            () => _resolveTier3MobileHtml(
              bvid: bvid,
              page: page,
              cookie: cookie,
              cancelToken: cancelToken,
            ),
          ];

      final List<String> tierLabels = <String>[
        'tier1_playinfo',
        'tier2_desktop_html',
        'tier3_mobile_html',
      ];

      for (int i = 0; i < tierResolvers.length; i++) {
        if (isCancelled()) {
          return;
        }
        final String tierLabel = tierLabels[i];
        List<String> candidateUrls;
        try {
          candidateUrls = await tierResolvers[i]();
        } catch (error) {
          if (isCancelled()) {
            return;
          }
          errors.add('$tierLabel: $error');
          continue;
        }
        if (candidateUrls.isEmpty) {
          errors.add('$tierLabel: no audio URL');
          continue;
        }

        final String downloadReferer = i == 2
            ? 'https://m.bilibili.com/video/$bvid?p=$page'
            : referer;
        final String downloadUserAgent = i == 2
            ? _mobileUserAgent
            : _desktopUserAgent;

        bool tierHadUnattemptedUrl = false;
        for (final String audioUrl in candidateUrls) {
          if (isCancelled()) {
            return;
          }
          if (!attemptedUrls.add(audioUrl)) {
            continue;
          }
          tierHadUnattemptedUrl = true;
          try {
            await for (final AudioFetchEvent event in _downloadToPartAndPromote(
              audioUrl: audioUrl,
              partFile: partFile,
              partMetaFile: partMetaFile,
              finalFile: finalFile,
              referer: downloadReferer,
              userAgent: downloadUserAgent,
              cookie: cookie,
              cancelToken: cancelToken,
              isCancelled: isCancelled,
            )) {
              if (isCancelled()) {
                return;
              }
              yield event;
              if (event is AudioFetchCompleted) {
                return;
              }
            }
          } catch (error) {
            if (isCancelled()) {
              return;
            }
            errors.add('$tierLabel download: $error');
            _deletePartArtifacts(partFile, partMetaFile);
          }
        }
        if (!tierHadUnattemptedUrl) {
          errors.add('$tierLabel: all candidate URLs already attempted');
        }
      }

      if (partFile.existsSync() && partFile.lengthSync() == 0) {
        _deletePartArtifacts(partFile, partMetaFile);
      }
      final String summary = errors.isEmpty
          ? 'Failed to fetch audio for $bvid (p$page)'
          : errors.join('; ');
      yield AudioFetchFailed(message: summary);
    } finally {
      if (identical(_inFlightLocks[lockKey], lock.future)) {
        final Future<void>? removed = _inFlightLocks.remove(lockKey);
        assert(removed == null || identical(removed, lock.future));
      }
      if (!lock.isCompleted) {
        lock.complete();
      }
    }
  }

  Future<String> _buildCookieHeader({
    required String referer,
    String? sessData,
    required CancelToken cancelToken,
  }) async {
    final List<String> parts = <String>[];
    try {
      final Response<dynamic> spiRes = await _dio.get<dynamic>(
        'https://api.bilibili.com/x/frontend/finger/spi',
        cancelToken: cancelToken,
        options: Options(
          followRedirects: false,
          headers: _desktopHeaders(referer: referer),
        ),
      );
      final Map<String, dynamic>? root = _asJsonMap(spiRes.data);
      final Map<String, dynamic>? data = _asJsonMap(root?['data']);
      final String? buvid3 = _nonEmptyString(data?['b_3']);
      final String? buvid4 = _nonEmptyString(data?['b_4']);
      if (buvid3 != null) {
        parts.add('buvid3=$buvid3');
      }
      if (buvid4 != null) {
        parts.add('buvid4=$buvid4');
      }
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) {
        rethrow;
      }
      // Proceed without buvid cookies if SPI endpoint is unreachable.
    }

    if (sessData != null && sessData.isNotEmpty) {
      parts.add('SESSDATA=$sessData');
    }
    return parts.join('; ');
  }

  Map<String, String> _desktopHeaders({
    required String referer,
    String? cookie,
  }) {
    return <String, String>{
      'User-Agent': _desktopUserAgent,
      'Referer': referer,
      if (cookie != null && cookie.isNotEmpty) 'Cookie': cookie,
    };
  }

  Future<List<String>> _resolveTier1Playinfo({
    required String bvid,
    required int page,
    required String referer,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    final int? cid = await _resolveCid(
      bvid: bvid,
      page: page,
      referer: referer,
      cookie: cookie,
      cancelToken: cancelToken,
    );
    if (cid == null) {
      return const <String>[];
    }

    final Map<String, String> headers = _desktopHeaders(
      referer: referer,
      cookie: cookie,
    );

    final ({String imgKey, String subKey})? wbiKeys = await _resolveWbiKeys(
      referer: referer,
      cookie: cookie,
      cancelToken: cancelToken,
    );
    if (wbiKeys != null) {
      try {
        final String query = signWbiParams(
          <String, String>{
            'bvid': bvid,
            'cid': '$cid',
            'fnval': '16',
            'fnver': '0',
            'fourk': '1',
          },
          wbiKeys.imgKey,
          wbiKeys.subKey,
        );
        final Response<dynamic> wbiRes = await _dio.get<dynamic>(
          'https://api.bilibili.com/x/player/wbi/playurl?$query',
          cancelToken: cancelToken,
          options: Options(
            followRedirects: false,
            headers: headers,
          ),
        );
        final List<String> wbiUrls = _extractAudioUrlsFromPlayinfo(wbiRes.data);
        if (wbiUrls.isNotEmpty) {
          return wbiUrls;
        }
      } catch (error) {
        if (error is DioException && CancelToken.isCancel(error)) {
          rethrow;
        }
        // Fall through to legacy playurl endpoint.
      }
    }

    final Response<dynamic> legacyRes = await _dio.get<dynamic>(
      'https://api.bilibili.com/x/player/playurl',
      queryParameters: <String, dynamic>{
        'bvid': bvid,
        'cid': cid,
        'fnval': 16,
        'fnver': 0,
        'fourk': 1,
      },
      cancelToken: cancelToken,
      options: Options(
        followRedirects: false,
        headers: headers,
      ),
    );
    return _extractAudioUrlsFromPlayinfo(legacyRes.data);
  }

  Future<int?> _resolveCid({
    required String bvid,
    required int page,
    required String referer,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    final Response<dynamic> viewRes = await _dio.get<dynamic>(
      'https://api.bilibili.com/x/web-interface/view',
      queryParameters: <String, dynamic>{'bvid': bvid},
      cancelToken: cancelToken,
      options: Options(
        followRedirects: false,
        headers: _desktopHeaders(referer: referer, cookie: cookie),
      ),
    );
    final Map<String, dynamic>? root = _asJsonMap(viewRes.data);
    final Map<String, dynamic>? data = _asJsonMap(root?['data']);
    if (data == null) {
      return null;
    }

    final Object? rawPages = data['pages'];
    if (rawPages is List<dynamic> && rawPages.isNotEmpty) {
      Map<String, dynamic>? matchedPage;
      bool hasExplicitPageNumbers = false;
      for (final Object? entry in rawPages) {
        final Map<String, dynamic>? pageMap = _asJsonMap(entry);
        if (pageMap == null) {
          continue;
        }
        final int? pNum = _asInt(pageMap['page']);
        if (pNum != null) {
          hasExplicitPageNumbers = true;
          if (pNum == page) {
            matchedPage = pageMap;
            break;
          }
        }
      }
      if (matchedPage == null && !hasExplicitPageNumbers) {
        matchedPage = (page >= 1 && page <= rawPages.length)
            ? _asJsonMap(rawPages[page - 1])
            : null;
      }
      if (matchedPage == null) {
        throw StateError('Page $page not found for $bvid');
      }

      final int? pageCid = _asInt(matchedPage['cid']);
      if (pageCid != null) {
        return pageCid;
      }
      throw StateError('Missing cid for $bvid page $page');
    }

    if (page != 1) {
      throw StateError('Page $page not found for $bvid');
    }
    return _asInt(data['cid']);
  }

  Future<({String imgKey, String subKey})?> _resolveWbiKeys({
    required String referer,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    try {
      final Response<dynamic> navRes = await _dio.get<dynamic>(
        'https://api.bilibili.com/x/web-interface/nav',
        cancelToken: cancelToken,
        options: Options(
          followRedirects: false,
          headers: _desktopHeaders(referer: referer, cookie: cookie),
        ),
      );
      final Map<String, dynamic>? root = _asJsonMap(navRes.data);
      final Map<String, dynamic>? data = _asJsonMap(root?['data']);
      final Map<String, dynamic>? wbiImg = _asJsonMap(data?['wbi_img']);
      final String? imgUrl = _nonEmptyString(wbiImg?['img_url']);
      final String? subUrl = _nonEmptyString(wbiImg?['sub_url']);
      if (imgUrl == null || subUrl == null) {
        return null;
      }
      return (imgKey: _extractKey(imgUrl), subKey: _extractKey(subUrl));
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) {
        rethrow;
      }
      return null;
    }
  }

  Future<List<String>> _resolveTier2DesktopHtml({
    required String bvid,
    required int page,
    required String referer,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    final Response<String> htmlRes = await _dio.get<String>(
      'https://www.bilibili.com/video/$bvid?p=$page',
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        headers: _desktopHeaders(referer: referer, cookie: cookie),
      ),
    );
    final String html = htmlRes.data ?? '';
    final RegExpMatch? match = _playinfoRe.firstMatch(html);
    if (match == null) {
      return const <String>[];
    }
    final String? jsonText = match.group(1);
    if (jsonText == null || jsonText.isEmpty) {
      return const <String>[];
    }
    return _extractAudioUrlsFromPlayinfo(jsonDecode(jsonText));
  }

  Future<List<String>> _resolveTier3MobileHtml({
    required String bvid,
    required int page,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    final String mobileUrl = 'https://m.bilibili.com/video/$bvid?p=$page';
    final Response<String> htmlRes = await _dio.get<String>(
      mobileUrl,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.plain,
        followRedirects: false,
        headers: <String, String>{
          'User-Agent': _mobileUserAgent,
          'Referer': mobileUrl,
          if (cookie.isNotEmpty) 'Cookie': cookie,
        },
      ),
    );
    final String html = htmlRes.data ?? '';

    final RegExpMatch? playinfoMatch = _playinfoRe.firstMatch(html);
    if (playinfoMatch != null) {
      final String? jsonText = playinfoMatch.group(1);
      if (jsonText != null && jsonText.isNotEmpty) {
        try {
          final List<String> urls = _extractAudioUrlsFromPlayinfo(
            jsonDecode(jsonText),
          );
          if (urls.isNotEmpty) {
            return urls;
          }
        } catch (_) {
          // Continue to regex fallbacks on mobile HTML.
        }
      }
    }

    final List<String> fallbackUrls = <String>[];
    final Set<String> seen = <String>{};

    final RegExpMatch? videoMatch = _videoTagSrcRe.firstMatch(html);
    if (videoMatch != null) {
      final String? src = _unescapeUrl(videoMatch.group(1));
      if (src != null && seen.add(src)) {
        fallbackUrls.add(src);
      }
    }

    final RegExpMatch? baseUrlMatch = _baseUrlJsonRe.firstMatch(html);
    if (baseUrlMatch != null) {
      final String? baseUrl = _unescapeUrl(baseUrlMatch.group(1));
      if (baseUrl != null && seen.add(baseUrl)) {
        fallbackUrls.add(baseUrl);
      }
    }

    return fallbackUrls;
  }

  Stream<AudioFetchEvent> _downloadToPartAndPromote({
    required String audioUrl,
    required File partFile,
    required File partMetaFile,
    required File finalFile,
    required String referer,
    required String userAgent,
    required String cookie,
    required CancelToken cancelToken,
    required bool Function() isCancelled,
  }) async* {
    _validateAudioUri(audioUrl);
    _PartFingerprint? savedMeta = _readPartMeta(partMetaFile);
    if (savedMeta == null || savedMeta.url != audioUrl) {
      if (partFile.existsSync() || partMetaFile.existsSync()) {
        _deletePartArtifacts(partFile, partMetaFile);
      }
      savedMeta = null;
    }

    int offset = partFile.existsSync() ? partFile.lengthSync() : 0;

    Response<ResponseBody> response = await _openAudioStream(
      audioUrl: audioUrl,
      offset: offset,
      referer: referer,
      userAgent: userAgent,
      cookie: cookie,
      cancelToken: cancelToken,
    );

    if (response.statusCode == 416) {
      await _discardResponseStream(response);
      _deletePartArtifacts(partFile, partMetaFile);
      savedMeta = null;
      offset = 0;
      response = await _openAudioStream(
        audioUrl: audioUrl,
        offset: 0,
        referer: referer,
        userAgent: userAgent,
        cookie: cookie,
        cancelToken: cancelToken,
      );
    }

    final int status = response.statusCode ?? 0;
    if (status != 200 && status != 206) {
      await _discardResponseStream(response);
      throw HttpException(
        'Unexpected HTTP status $status downloading audio',
        uri: Uri.tryParse(audioUrl),
      );
    }

    final String? contentType = response.headers.value(
      HttpHeaders.contentTypeHeader,
    );
    if (_isDisallowedContentType(contentType)) {
      await _discardResponseStream(response);
      throw FormatException(
        'Unexpected non-audio Content-Type "$contentType" downloading audio',
      );
    }

    final String? etag = response.headers.value(HttpHeaders.etagHeader);
    final bool isAppend = status == 206 && offset > 0;
    if (isAppend) {
      final int? rangeStart = _contentRangeStart(
        response.headers.value(HttpHeaders.contentRangeHeader),
      );
      if (rangeStart != offset) {
        await _discardResponseStream(response);
        _deletePartArtifacts(partFile, partMetaFile);
        throw StateError(
          'Content-Range start ${rangeStart ?? 'missing'} does not match '
          'requested offset $offset',
        );
      }
      if (savedMeta?.etag != null && etag != null && savedMeta!.etag != etag) {
        await _discardResponseStream(response);
        _deletePartArtifacts(partFile, partMetaFile);
        throw StateError('ETag changed while resuming partial download');
      }
    }
    if (!isAppend) {
      offset = 0;
    }

    final int? totalBytes = _resolveTotalBytes(
      headers: response.headers,
      offset: offset,
      isPartial: isAppend,
    );

    final ResponseBody? body = response.data;
    if (body == null) {
      throw StateError('Empty audio response body');
    }

    _writePartMeta(
      partMetaFile,
      url: audioUrl,
      etag: isAppend ? (etag ?? savedMeta?.etag) : etag,
    );

    int received = offset;
    final RandomAccessFile raf = partFile.openSync(
      mode: isAppend ? FileMode.append : FileMode.write,
    );
    try {
      await for (final List<int> chunk in body.stream) {
        if (isCancelled()) {
          return;
        }
        raf.writeFromSync(chunk);
        received += chunk.length;
        yield AudioFetchProgress(
          receivedBytes: received,
          totalBytes: totalBytes,
        );
      }
    } finally {
      try {
        raf.flushSync();
      } finally {
        raf.closeSync();
      }
    }

    if (isCancelled()) {
      return;
    }

    if (totalBytes != null && received != totalBytes) {
      _deletePartArtifacts(partFile, partMetaFile);
      throw StateError(
        'Incomplete audio download ($received of $totalBytes bytes)',
      );
    }

    if (!partFile.existsSync() || partFile.lengthSync() <= 0) {
      _deletePartArtifacts(partFile, partMetaFile);
      throw StateError('Downloaded audio file is empty');
    }

    if (_looksLikeTextErrorPayload(partFile)) {
      _deletePartArtifacts(partFile, partMetaFile);
      throw const FormatException(
        'Downloaded payload appears to be an HTML/JSON error page',
      );
    }

    _promotePartFileAtomically(partFile, finalFile);
    _deleteFileIfExists(partMetaFile);
    yield AudioFetchCompleted(localPath: finalFile.path);
  }

  Future<Response<ResponseBody>> _openAudioStream({
    required String audioUrl,
    required int offset,
    required String referer,
    required String userAgent,
    required String cookie,
    required CancelToken cancelToken,
  }) async {
    Uri currentUri = _validateAudioUri(audioUrl);
    for (int hop = 0; hop <= _maxAudioRedirects; hop++) {
      final bool allowCookie =
          cookie.isNotEmpty && _isBilibiliCookieHost(currentUri);
      final Response<ResponseBody> response = await _dio.get<ResponseBody>(
        currentUri.toString(),
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: false,
          headers: <String, String>{
            'User-Agent': userAgent,
            'Referer': referer,
            if (allowCookie) 'Cookie': cookie,
            if (offset > 0) 'Range': 'bytes=$offset-',
          },
          validateStatus: (int? status) =>
              status != null &&
              (status == 200 ||
                  status == 206 ||
                  status == 416 ||
                  status == 301 ||
                  status == 302 ||
                  status == 303 ||
                  status == 307 ||
                  status == 308),
        ),
      );
      final int status = response.statusCode ?? 0;
      if (status == 301 ||
          status == 302 ||
          status == 303 ||
          status == 307 ||
          status == 308) {
        await _discardResponseStream(response);
        if (hop == _maxAudioRedirects) {
          throw StateError('Too many redirects downloading audio');
        }
        final String? location = response.headers.value(
          HttpHeaders.locationHeader,
        );
        if (location == null || location.isEmpty) {
          throw StateError('Redirect HTTP $status missing Location header');
        }
        final Uri nextUri = currentUri.resolve(location);
        if (!isAllowedAudioUri(nextUri)) {
          throw StateError('Blocked untrusted or non-HTTPS redirect: $nextUri');
        }
        currentUri = nextUri;
        continue;
      }
      return response;
    }
    throw StateError('Too many redirects downloading audio');
  }

  static Future<void> _discardResponseStream(
    Response<ResponseBody> response,
  ) async {
    final ResponseBody? body = response.data;
    if (body == null) {
      return;
    }
    try {
      final StreamSubscription<List<int>> sub = body.stream.listen((_) {});
      await sub.cancel();
    } catch (_) {
      // Best-effort cleanup so HTTP sockets are released promptly.
    }
  }

  static bool _isDisallowedContentType(String? rawContentType) {
    if (rawContentType == null || rawContentType.trim().isEmpty) {
      return false;
    }
    final String mediaType = rawContentType.split(';').first.trim().toLowerCase();
    return mediaType == 'text/html' ||
        mediaType == 'text/plain' ||
        mediaType == 'text/xml' ||
        mediaType == 'application/json' ||
        mediaType == 'application/xml' ||
        mediaType == 'application/xhtml+xml';
  }

  static bool _looksLikeTextErrorPayload(File file) {
    final RandomAccessFile raf = file.openSync(mode: FileMode.read);
    try {
      final List<int> header = raf.readSync(_headerInspectBytes);
      for (final int byte in header) {
        if (byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D) {
          continue;
        }
        // Reject payloads starting with '<', '{', or '[' (HTML/XML/JSON).
        return byte == 0x3C || byte == 0x7B || byte == 0x5B;
      }
      return true;
    } finally {
      raf.closeSync();
    }
  }

  static void _promotePartFileAtomically(File partFile, File finalFile) {
    final File backupFile = File('${finalFile.path}.bak');
    _deleteFileIfExists(backupFile);
    bool hadExisting = false;
    if (finalFile.existsSync()) {
      finalFile.renameSync(backupFile.path);
      hadExisting = true;
    }
    try {
      partFile.renameSync(finalFile.path);
    } catch (_) {
      if (hadExisting && backupFile.existsSync() && !finalFile.existsSync()) {
        backupFile.renameSync(finalFile.path);
      }
      rethrow;
    }
    if (hadExisting) {
      try {
        _deleteFileIfExists(backupFile);
      } catch (_) {
        // Best-effort cleanup once the new file is in place.
      }
    }
  }

  static void _deleteFileIfExists(File file) {
    if (file.existsSync()) {
      file.deleteSync();
    }
  }

  static void _deletePartArtifacts(File partFile, File partMetaFile) {
    _deleteFileIfExists(partFile);
    _deleteFileIfExists(partMetaFile);
  }

  static _PartFingerprint? _readPartMeta(File metaFile) {
    if (!metaFile.existsSync()) {
      return null;
    }
    try {
      final Object? decoded = jsonDecode(metaFile.readAsStringSync());
      final Map<String, dynamic>? map = _asJsonMap(decoded);
      final String? url = _nonEmptyString(map?['url']);
      if (url == null) {
        return null;
      }
      return _PartFingerprint(
        url: url,
        etag: _nonEmptyString(map?['etag']),
      );
    } catch (_) {
      return null;
    }
  }

  static void _writePartMeta(
    File metaFile, {
    required String url,
    String? etag,
  }) {
    final String payload = jsonEncode(<String, String?>{
      'url': url,
      if (etag != null && etag.isNotEmpty) 'etag': etag,
    });
    metaFile.writeAsStringSync(payload, flush: true);
  }

  static int? _contentRangeStart(String? contentRange) {
    if (contentRange == null) {
      return null;
    }
    final RegExpMatch? match = RegExp(
      r'^bytes\s+(\d+)-\d+/\d+$',
      caseSensitive: false,
    ).firstMatch(contentRange.trim());
    return match == null ? null : int.tryParse(match.group(1)!);
  }

  static int? _resolveTotalBytes({
    required Headers headers,
    required int offset,
    required bool isPartial,
  }) {
    if (isPartial) {
      final String? contentRange = headers.value(
        HttpHeaders.contentRangeHeader,
      );
      if (contentRange != null) {
        final int slashIndex = contentRange.lastIndexOf('/');
        if (slashIndex >= 0 && slashIndex + 1 < contentRange.length) {
          final int? parsed = int.tryParse(
            contentRange.substring(slashIndex + 1).trim(),
          );
          if (parsed != null && parsed > 0) {
            return parsed;
          }
        }
      }
    }

    final String? contentLengthRaw = headers.value(
      HttpHeaders.contentLengthHeader,
    );
    final int? contentLength = contentLengthRaw == null
        ? null
        : int.tryParse(contentLengthRaw.trim());
    if (contentLength == null || contentLength <= 0) {
      return null;
    }
    return isPartial ? offset + contentLength : contentLength;
  }

  static List<String> _extractAudioUrlsFromPlayinfo(Object? rawPayload) {
    final Map<String, dynamic>? root = _asJsonMap(rawPayload);
    if (root == null) {
      return const <String>[];
    }
    final int? code = _asInt(root['code']);
    if (code != null && code != 0) {
      return const <String>[];
    }

    final List<String> urls = <String>[];
    final Set<String> seen = <String>{};
    void addUrl(Object? raw) {
      final String? url = _nonEmptyString(raw);
      if (url != null && seen.add(url)) {
        urls.add(url);
      }
    }

    void addUrlList(Object? rawList) {
      if (rawList is List<dynamic>) {
        for (final Object? entry in rawList) {
          addUrl(entry);
        }
      }
    }

    final Map<String, dynamic> data = _asJsonMap(root['data']) ?? root;
    final Map<String, dynamic>? dash = _asJsonMap(data['dash']);
    final Object? rawAudios = dash?['audio'];
    if (rawAudios is List<dynamic> && rawAudios.isNotEmpty) {
      final List<Map<String, dynamic>> audioStreams = rawAudios
          .map(_asJsonMap)
          .whereType<Map<String, dynamic>>()
          .toList();
      audioStreams.sort(
        (Map<String, dynamic> a, Map<String, dynamic> b) =>
            (_asInt(a['bandwidth']) ?? 0).compareTo(
              _asInt(b['bandwidth']) ?? 0,
            ),
      );
      for (final Map<String, dynamic> stream in audioStreams) {
        addUrl(stream['baseUrl']);
        addUrl(stream['base_url']);
        addUrlList(stream['backupUrl']);
        addUrlList(stream['backup_url']);
      }
    }

    final Object? rawDurl = data['durl'];
    if (rawDurl is List<dynamic> && rawDurl.isNotEmpty) {
      for (final Object? entry in rawDurl) {
        final Map<String, dynamic>? durl = _asJsonMap(entry);
        if (durl == null) {
          continue;
        }
        addUrl(durl['url']);
        addUrlList(durl['backup_url']);
        addUrlList(durl['backupUrl']);
      }
    }

    return urls;
  }

  static Map<String, dynamic>? _asJsonMap(Object? value) {
    if (value is Map<String, dynamic>) {
      return value;
    }
    if (value is Map<Object?, Object?>) {
      return value.map<String, dynamic>(
        (Object? key, Object? val) => MapEntry<String, dynamic>('$key', val),
      );
    }
    return null;
  }

  static int? _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static String? _nonEmptyString(Object? value) {
    if (value is String && value.isNotEmpty) {
      return value;
    }
    return null;
  }

  static String? _unescapeUrl(String? raw) {
    if (raw == null || raw.isEmpty) {
      return null;
    }
    final String normalized = raw
        .replaceAll(r'\/', '/')
        .replaceAll(r'\u002F', '/')
        .replaceAll(r'\u0026', '&')
        .replaceAll('&amp;', '&');
    if (normalized.startsWith('//')) {
      return 'https:$normalized';
    }
    return normalized;
  }
}

final class _PartFingerprint {
  const _PartFingerprint({required this.url, this.etag});

  final String url;
  final String? etag;
}
