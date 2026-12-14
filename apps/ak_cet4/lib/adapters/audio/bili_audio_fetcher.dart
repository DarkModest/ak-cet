import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cet4_core/cet4_core.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Fetches and caches Bilibili listening audio tracks with WBI signing,
/// 3-tier stream URL fallback, and atomic `.part` HTTP Range resume.
final class BiliAudioFetcher implements BiliAudioFetcherPort {
  BiliAudioFetcher({
    Dio? dio,
    Future<Directory> Function()? cacheDirectoryProvider,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 8),
               receiveTimeout: const Duration(seconds: 30),
             ),
           ),
       _cacheDirectoryProvider =
           cacheDirectoryProvider ?? getApplicationCacheDirectory;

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

  Future<File> _finalFile(String bvid, int page) async {
    final Directory dir = await _audioCacheDirectory();
    return File(p.join(dir.path, '${bvid}_p$page.m4a'));
  }

  @override
  Future<String?> cachedAudioPath(String bvid, int page) async {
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
  }) async* {
    final String? cached = await cachedAudioPath(bvid, page);
    if (cached != null) {
      yield AudioFetchCompleted(localPath: cached);
      return;
    }

    final String lockKey = '${bvid}_p$page';
    while (_inFlightLocks.containsKey(lockKey)) {
      try {
        await _inFlightLocks[lockKey];
      } catch (_) {
        // Prior fetch failed; re-check cache or retry below.
      }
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
      final String referer = 'https://www.bilibili.com/video/$bvid?p=$page';

      yield const AudioFetchProgress(receivedBytes: 0);

      final String cookie = await _buildCookieHeader(
        referer: referer,
        sessData: sessData,
      );

      final List<String> errors = <String>[];
      final Set<String> attemptedUrls = <String>{};
      final List<Future<List<String>> Function()> tierResolvers =
          <Future<List<String>> Function()>[
            () => _resolveTier1Playinfo(
              bvid: bvid,
              page: page,
              referer: referer,
              cookie: cookie,
            ),
            () => _resolveTier2DesktopHtml(
              bvid: bvid,
              page: page,
              referer: referer,
              cookie: cookie,
            ),
            () =>
                _resolveTier3MobileHtml(bvid: bvid, page: page, cookie: cookie),
          ];

      final List<String> tierLabels = <String>[
        'tier1_playinfo',
        'tier2_desktop_html',
        'tier3_mobile_html',
      ];

      for (int i = 0; i < tierResolvers.length; i++) {
        final String tierLabel = tierLabels[i];
        List<String> candidateUrls;
        try {
          candidateUrls = await tierResolvers[i]();
        } catch (error) {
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
          if (!attemptedUrls.add(audioUrl)) {
            continue;
          }
          tierHadUnattemptedUrl = true;
          try {
            await for (final AudioFetchEvent event in _downloadToPartAndPromote(
              audioUrl: audioUrl,
              partFile: partFile,
              finalFile: finalFile,
              referer: downloadReferer,
              userAgent: downloadUserAgent,
              cookie: cookie,
            )) {
              yield event;
              if (event is AudioFetchCompleted) {
                return;
              }
            }
          } catch (error) {
            errors.add('$tierLabel download: $error');
            if (partFile.existsSync()) {
              partFile.deleteSync();
            }
          }
        }
        if (!tierHadUnattemptedUrl) {
          errors.add('$tierLabel: all candidate URLs already attempted');
        }
      }

      if (partFile.existsSync() && partFile.lengthSync() == 0) {
        partFile.deleteSync();
      }
      final String summary = errors.isEmpty
          ? 'Failed to fetch audio for $bvid (p$page)'
          : errors.join('; ');
      yield AudioFetchFailed(message: summary);
    } finally {
      if (identical(_inFlightLocks[lockKey], lock.future)) {
        unawaited(_inFlightLocks.remove(lockKey));
      }
      if (!lock.isCompleted) {
        lock.complete();
      }
    }
  }

  Future<String> _buildCookieHeader({
    required String referer,
    String? sessData,
  }) async {
    final List<String> parts = <String>[];
    try {
      final Response<dynamic> spiRes = await _dio.get<dynamic>(
        'https://api.bilibili.com/x/frontend/finger/spi',
        options: Options(headers: _desktopHeaders(referer: referer)),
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
    } catch (_) {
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
  }) async {
    final int? cid = await _resolveCid(
      bvid: bvid,
      page: page,
      referer: referer,
      cookie: cookie,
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
          options: Options(headers: headers),
        );
        final List<String> wbiUrls = _extractAudioUrlsFromPlayinfo(wbiRes.data);
        if (wbiUrls.isNotEmpty) {
          return wbiUrls;
        }
      } catch (_) {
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
      options: Options(headers: headers),
    );
    return _extractAudioUrlsFromPlayinfo(legacyRes.data);
  }

  Future<int?> _resolveCid({
    required String bvid,
    required int page,
    required String referer,
    required String cookie,
  }) async {
    final Response<dynamic> viewRes = await _dio.get<dynamic>(
      'https://api.bilibili.com/x/web-interface/view',
      queryParameters: <String, dynamic>{'bvid': bvid},
      options: Options(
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
      Map<String, dynamic>? firstPage;
      for (final Object? entry in rawPages) {
        final Map<String, dynamic>? pageMap = _asJsonMap(entry);
        if (pageMap == null) {
          continue;
        }
        firstPage ??= pageMap;
        final int? pNum = _asInt(pageMap['page']);
        if (pNum == page) {
          matchedPage = pageMap;
          break;
        }
      }
      matchedPage ??= (page >= 1 && page <= rawPages.length)
          ? _asJsonMap(rawPages[page - 1])
          : null;
      matchedPage ??= firstPage;

      final int? pageCid = _asInt(matchedPage?['cid']);
      if (pageCid != null) {
        return pageCid;
      }
    }

    return _asInt(data['cid']);
  }

  Future<({String imgKey, String subKey})?> _resolveWbiKeys({
    required String referer,
    required String cookie,
  }) async {
    try {
      final Response<dynamic> navRes = await _dio.get<dynamic>(
        'https://api.bilibili.com/x/web-interface/nav',
        options: Options(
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
    } catch (_) {
      return null;
    }
  }

  Future<List<String>> _resolveTier2DesktopHtml({
    required String bvid,
    required int page,
    required String referer,
    required String cookie,
  }) async {
    final Response<String> htmlRes = await _dio.get<String>(
      'https://www.bilibili.com/video/$bvid?p=$page',
      options: Options(
        responseType: ResponseType.plain,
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
  }) async {
    final String mobileUrl = 'https://m.bilibili.com/video/$bvid?p=$page';
    final Response<String> htmlRes = await _dio.get<String>(
      mobileUrl,
      options: Options(
        responseType: ResponseType.plain,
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
    required File finalFile,
    required String referer,
    required String userAgent,
    required String cookie,
  }) async* {
    int offset = partFile.existsSync() ? partFile.lengthSync() : 0;

    Response<ResponseBody> response = await _openAudioStream(
      audioUrl: audioUrl,
      offset: offset,
      referer: referer,
      userAgent: userAgent,
      cookie: cookie,
    );

    if (response.statusCode == 416) {
      if (partFile.existsSync()) {
        partFile.deleteSync();
      }
      offset = 0;
      response = await _openAudioStream(
        audioUrl: audioUrl,
        offset: 0,
        referer: referer,
        userAgent: userAgent,
        cookie: cookie,
      );
    }

    final int status = response.statusCode ?? 0;
    if (status != 200 && status != 206) {
      throw HttpException(
        'Unexpected HTTP status $status downloading audio',
        uri: Uri.tryParse(audioUrl),
      );
    }

    final bool isAppend = status == 206 && offset > 0;
    if (isAppend) {
      final int? rangeStart = _contentRangeStart(
        response.headers.value(HttpHeaders.contentRangeHeader),
      );
      if (rangeStart != offset) {
        if (partFile.existsSync()) {
          partFile.deleteSync();
        }
        throw StateError(
          'Content-Range start ${rangeStart ?? 'missing'} does not match '
          'requested offset $offset',
        );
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

    int received = offset;
    final RandomAccessFile raf = partFile.openSync(
      mode: isAppend ? FileMode.append : FileMode.write,
    );
    try {
      await for (final Uint8List chunk in body.stream) {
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

    if (totalBytes != null && received != totalBytes) {
      if (partFile.existsSync()) {
        partFile.deleteSync();
      }
      throw StateError(
        'Incomplete audio download ($received of $totalBytes bytes)',
      );
    }

    if (!partFile.existsSync() || partFile.lengthSync() <= 0) {
      if (partFile.existsSync()) {
        partFile.deleteSync();
      }
      throw StateError('Downloaded audio file is empty');
    }

    if (finalFile.existsSync()) {
      finalFile.deleteSync();
    }
    partFile.renameSync(finalFile.path);
    yield AudioFetchCompleted(localPath: finalFile.path);
  }

  Future<Response<ResponseBody>> _openAudioStream({
    required String audioUrl,
    required int offset,
    required String referer,
    required String userAgent,
    required String cookie,
  }) {
    return _dio.get<ResponseBody>(
      audioUrl,
      options: Options(
        responseType: ResponseType.stream,
        headers: <String, String>{
          'User-Agent': userAgent,
          'Referer': referer,
          if (cookie.isNotEmpty) 'Cookie': cookie,
          if (offset > 0) 'Range': 'bytes=$offset-',
        },
        validateStatus: (int? status) =>
            status != null && (status == 200 || status == 206 || status == 416),
      ),
    );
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
