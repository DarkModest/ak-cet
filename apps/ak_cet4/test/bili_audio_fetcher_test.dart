import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ak_cet4/adapters/audio/bili_audio_fetcher.dart';
import 'package:cet_core/cet_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

const String _imgKey = '7cd084941338484aae1ad9425b84077c';
const String _subKey = '4932caff0ff746eab6f01bf08b70ac45';
const List<int> _defaultAudioBytes = <int>[65, 66, 67, 68, 69, 70];

void main() {
  group('BiliAudioFetcher', () {
    late Directory tempRoot;
    late _FakeBili backend;
    late Dio dio;
    late BiliAudioFetcher fetcher;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('bili_test_');
      backend = _FakeBili();
      dio = Dio();
      dio.httpClientAdapter = backend;

      Future<Directory> cacheDirectoryProvider() async {
        return tempRoot;
      }

      fetcher = BiliAudioFetcher(
        dio: dio,
        cacheDirectoryProvider: cacheDirectoryProvider,
        allowedAudioHostSuffixes: const <String>['cdn.example.com'],
      );
    });

    tearDown(() async {
      dio.close(force: true);
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test(
      'signWbiParams matches standard WBI MD5 over sorted filtered params',
      () {
        final Map<String, String> params = <String, String>{
          'bvid': 'BV1xx411c7mD',
          'cid': '123456',
          'fnval': '16',
          'fnver': '0',
          'fourk': '1',
        };

        final String signed = BiliAudioFetcher.signWbiParams(
          params,
          _imgKey,
          _subKey,
          wtsOverride: 1700000000,
        );

        expect(
          signed,
          'bvid=BV1xx411c7mD&cid=123456&fnval=16&fnver=0&fourk=1'
          '&wts=1700000000&w_rid=c95d6f580f479dcad1060be3d09a4146',
        );

        final String again = BiliAudioFetcher.signWbiParams(
          params,
          _imgKey,
          _subKey,
          wtsOverride: 1700000000,
        );
        expect(again, signed);

        final String filtered = BiliAudioFetcher.signWbiParams(
          <String, String>{
            'bvid': "BV1ab!c(d)e*f'g",
            'cid': '9',
            'fnval': '16',
          },
          _imgKey,
          _subKey,
          wtsOverride: 1712345678,
        );
        expect(
          filtered,
          'bvid=BV1abcdefg&cid=9&fnval=16&wts=1712345678'
          '&w_rid=d81ee515a493a254432a6f64a6fc3709',
        );
      },
    );

    test(
      'cachedAudioPath returns null for absent and zero-byte files',
      () async {
        expect(await fetcher.cachedAudioPath('BV1cache0001', 1), isNull);

        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final File emptyFile = File(
          _cacheFilePath(tempRoot, 'BV1cache0001', 1),
        );
        await emptyFile.writeAsBytes(<int>[]);

        expect(await fetcher.cachedAudioPath('BV1cache0001', 1), isNull);
      },
    );

    test(
      'cache hit emits AudioFetchCompleted without any HTTP request',
      () async {
        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final File cachedFile = File(
          _cacheFilePath(tempRoot, 'BV1cache0002', 3),
        );
        await cachedFile.writeAsBytes(utf8.encode('cached-audio'));

        final String? cachedPath = await fetcher.cachedAudioPath(
          'BV1cache0002',
          3,
        );
        expect(cachedPath, isNotNull);

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio('BV1cache0002', 3)
            .toList();

        expect(events, hasLength(1));
        final AudioFetchCompleted completed =
            events.single as AudioFetchCompleted;
        expect(completed.localPath, cachedPath);
        expect(backend.requests, isEmpty);
      },
    );

    test(
      'tier 1 picks lowest-bandwidth dash audio and forwards SESSDATA',
      () async {
        final String bvid = 'BV1tier10001';
        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'id': 30280,
            'bandwidth': 96000,
            'baseUrl': 'https://cdn.example.com/audio/mid.m4a',
          },
          <String, dynamic>{
            'id': 30216,
            'bandwidth': 32000,
            'baseUrl': 'https://cdn.example.com/audio/low.m4a',
          },
          <String, dynamic>{
            'id': 30232,
            'bandwidth': 128000,
            'baseUrl': 'https://cdn.example.com/audio/high.m4a',
          },
        ]);

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1, sessData: 'sess-token-123')
            .toList();

        final List<AudioFetchCompleted> completed = events
            .whereType<AudioFetchCompleted>()
            .toList();
        expect(completed, hasLength(1));
        expect(backend.audioRequests, hasLength(1));

        final RequestOptions audioRequest = backend.audioRequests.single;
        expect(audioRequest.uri.path, '/audio/low.m4a');
        expect(
          _headerValue(audioRequest, HttpHeaders.refererHeader),
          'https://www.bilibili.com/video/$bvid?p=1',
        );
        expect(
          _headerValue(audioRequest, HttpHeaders.cookieHeader),
          isEmpty,
          reason: 'SESSDATA/cookies must not be sent to CDN hosts',
        );

        final RequestOptions wbiRequest = backend.requests.singleWhere(
          (RequestOptions request) =>
              request.uri.path == '/x/player/wbi/playurl',
        );
        expect(wbiRequest.followRedirects, isFalse);
        final String apiCookie = _headerValue(
          wbiRequest,
          HttpHeaders.cookieHeader,
        );
        expect(apiCookie, contains('buvid3=mock-buvid3'));
        expect(apiCookie, contains('SESSDATA=sess-token-123'));
        expect(
          wbiRequest.uri.queryParameters['w_rid'],
          matches(RegExp(r'^[0-9a-f]{32}$')),
        );
        expect(wbiRequest.uri.queryParameters['bvid'], bvid);

        expect(
          backend.requests.any(
            (RequestOptions request) => request.uri.path == '/x/player/playurl',
          ),
          isFalse,
        );

        final File audioFile = File(completed.single.localPath);
        expect(await audioFile.exists(), isTrue);
        expect(await audioFile.readAsBytes(), _defaultAudioBytes);
      },
    );

    test(
      'falls back to desktop HTML playinfo when tier 1 yields no audio',
      () async {
        final String bvid = 'BV1tier20001';
        backend.wbiPlayurlPayload = <String, dynamic>{
          'code': -404,
          'message': 'not found',
        };
        backend.legacyPlayurlPayload = _emptyPlayurlPayload();
        final String desktopJson = jsonEncode(
          _playinfoPayload(<Map<String, dynamic>>[
            <String, dynamic>{
              'bandwidth': 64000,
              'baseUrl': 'https://cdn.example.com/audio/desktop.m4a',
            },
          ]),
        );
        backend.desktopHtml =
            '<html><script>window.__playinfo__ = $desktopJson</script></html>';

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        expect(events.whereType<AudioFetchCompleted>(), hasLength(1));
        expect(
          backend.requests.any(
            (RequestOptions request) => request.uri.path == '/x/player/playurl',
          ),
          isTrue,
        );
        expect(
          backend.requests.any(
            (RequestOptions request) =>
                request.uri.host == 'www.bilibili.com' &&
                request.uri.path == '/video/$bvid',
          ),
          isTrue,
        );
        expect(backend.audioRequests.single.uri.path, '/audio/desktop.m4a');
        expect(
          backend.requests.any(
            (RequestOptions request) => request.uri.host == 'm.bilibili.com',
          ),
          isFalse,
        );
      },
    );

    test('falls back to mobile HTML when tier 1 and tier 2 fail', () async {
      final String bvid = 'BV1tier30001';
      backend.wbiPlayurlPayload = <String, dynamic>{
        'code': -404,
        'message': 'not found',
      };
      backend.legacyPlayurlPayload = _emptyPlayurlPayload();
      backend.desktopHtml = '<html><body>no playinfo here</body></html>';
      backend.mobileHtml =
          '<html><body><video src="https://cdn.example.com/audio/mobile.m4a">'
          '</video></body></html>';

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 2, sessData: 'mobile-session')
          .toList();

      expect(events.whereType<AudioFetchCompleted>(), hasLength(1));
      expect(
        backend.requests.any(
          (RequestOptions request) =>
              request.uri.host == 'm.bilibili.com' &&
              request.uri.path == '/video/$bvid',
        ),
        isTrue,
      );

      final RequestOptions mobileRequest = backend.requests.singleWhere(
        (RequestOptions request) =>
            request.uri.host == 'm.bilibili.com' &&
            request.uri.path == '/video/$bvid',
      );
      expect(mobileRequest.followRedirects, isFalse);
      expect(
        _headerValue(mobileRequest, HttpHeaders.cookieHeader),
        contains('SESSDATA=mobile-session'),
      );

      final RequestOptions audioRequest = backend.audioRequests.single;
      expect(audioRequest.uri.path, '/audio/mobile.m4a');
      expect(
        _headerValue(audioRequest, HttpHeaders.refererHeader),
        'https://m.bilibili.com/video/$bvid?p=2',
      );
      expect(
        _headerValue(audioRequest, HttpHeaders.userAgentHeader),
        contains('iPhone'),
      );
      expect(
        _headerValue(audioRequest, HttpHeaders.cookieHeader),
        isEmpty,
        reason: 'SESSDATA/cookies must not be sent to CDN hosts',
      );
    });

    test(
      'resumes a seeded .part file with HTTP 206 Range and promotes it',
      () async {
        final String bvid = 'BV1range0001';
        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'bandwidth': 32000,
            'baseUrl': 'https://cdn.example.com/audio/range.m4a',
          },
        ]);

        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
        final File partFile = File('$finalPath.part');
        await partFile.writeAsBytes(<int>[1, 2, 3, 4, 5]);
        await File('$finalPath.part.meta').writeAsString(
          jsonEncode(<String, String>{
            'url': 'https://cdn.example.com/audio/range.m4a',
          }),
        );

        backend.audioAttempts.add(
          const _AudioAttempt(
            statusCode: 206,
            body: <int>[6, 7, 8, 9, 10],
            totalBytes: 10,
          ),
        );

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        expect(backend.audioRequests, hasLength(1));
        expect(
          _headerValue(backend.audioRequests.single, HttpHeaders.rangeHeader),
          'bytes=5-',
        );
        expect(await partFile.exists(), isFalse);

        final List<AudioFetchProgress> progress = events
            .whereType<AudioFetchProgress>()
            .toList();
        expect(progress.last.receivedBytes, 10);
        expect(progress.last.totalBytes, 10);
        expect(progress.last.fraction, 1.0);

        final AudioFetchCompleted completed = events
            .whereType<AudioFetchCompleted>()
            .single;
        final File finalFile = File(completed.localPath);
        expect(await finalFile.exists(), isTrue);
        expect(await finalFile.readAsBytes(), <int>[
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
          9,
          10,
        ]);
      },
    );

    test(
      'a 206 whose Content-Range starts at another offset is rejected',
      () async {
        final String bvid = 'BV1range0003';
        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'bandwidth': 32000,
            'baseUrl': 'https://cdn.example.com/audio/range-bad.m4a',
          },
        ]);
        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
        final File partFile = File('$finalPath.part');
        await partFile.writeAsBytes(<int>[1, 2, 3, 4, 5]);
        await File('$finalPath.part.meta').writeAsString(
          jsonEncode(<String, String>{
            'url': 'https://cdn.example.com/audio/range-bad.m4a',
          }),
        );

        backend.audioAttempts.add(
          const _AudioAttempt(
            statusCode: 206,
            body: <int>[6, 7, 8, 9, 10],
            totalBytes: 10,
            contentRange: 'bytes 0-4/10',
          ),
        );

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        final AudioFetchFailed failed = events
            .whereType<AudioFetchFailed>()
            .single;
        expect(failed.message, contains('Content-Range'));
        expect(await partFile.exists(), isFalse);
      },
    );

    test('HTTP 416 clears a stale .part and retries from byte zero', () async {
      final String bvid = 'BV1range0002';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': 'https://cdn.example.com/audio/stale.m4a',
        },
      ]);

      final Directory cacheDir = _cacheDirectory(tempRoot);
      await cacheDir.create(recursive: true);
      final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
      final File partFile = File('$finalPath.part');
      await partFile.writeAsBytes(<int>[1, 2, 3, 4, 5]);
      await File('$finalPath.part.meta').writeAsString(
        jsonEncode(<String, String>{
          'url': 'https://cdn.example.com/audio/stale.m4a',
        }),
      );

      backend.audioAttempts.add(
        const _AudioAttempt(statusCode: 416, body: <int>[]),
      );
      backend.audioAttempts.add(
        const _AudioAttempt(
          statusCode: 200,
          body: <int>[11, 12, 13, 14, 15, 16],
        ),
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      expect(backend.audioRequests, hasLength(2));
      expect(
        _headerValue(backend.audioRequests.first, HttpHeaders.rangeHeader),
        'bytes=5-',
      );
      expect(
        _headerValue(backend.audioRequests.last, HttpHeaders.rangeHeader),
        isEmpty,
      );
      expect(await partFile.exists(), isFalse);

      final AudioFetchCompleted completed = events
          .whereType<AudioFetchCompleted>()
          .single;
      expect(await File(completed.localPath).readAsBytes(), <int>[
        11,
        12,
        13,
        14,
        15,
        16,
      ]);
    });

    test(
      'unrecoverable download failure cleans a stale .part and fails',
      () async {
        final String bvid = 'BV1fail00001';
        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'bandwidth': 32000,
            'baseUrl': 'https://cdn.example.com/audio/fail.m4a',
          },
        ]);

        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
        final File partFile = File('$finalPath.part');
        await partFile.writeAsBytes(<int>[9, 9, 9]);
        await File('$finalPath.part.meta').writeAsString(
          jsonEncode(<String, String>{
            'url': 'https://cdn.example.com/audio/fail.m4a',
          }),
        );

        backend.audioAttempts.add(
          const _AudioAttempt(statusCode: 500, body: <int>[]),
        );

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        expect(events.last, isA<AudioFetchFailed>());
        expect(backend.audioRequests, hasLength(1));
        expect(
          _headerValue(backend.audioRequests.single, HttpHeaders.rangeHeader),
          'bytes=3-',
        );
        expect(await partFile.exists(), isFalse);
        expect(await File(finalPath).exists(), isFalse);
      },
    );

    test(
      'empty download body cleans the empty .part and emits failure',
      () async {
        final String bvid = 'BV1fail00002';
        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'bandwidth': 32000,
            'baseUrl': 'https://cdn.example.com/audio/empty.m4a',
          },
        ]);

        final Directory cacheDir = _cacheDirectory(tempRoot);
        await cacheDir.create(recursive: true);
        final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
        final File partFile = File('$finalPath.part');
        await partFile.writeAsBytes(<int>[9, 9, 9]);
        await File('$finalPath.part.meta').writeAsString(
          jsonEncode(<String, String>{
            'url': 'https://cdn.example.com/audio/empty.m4a',
          }),
        );

        backend.audioAttempts.add(
          const _AudioAttempt(statusCode: 200, body: <int>[]),
        );

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        expect(events.last, isA<AudioFetchFailed>());
        expect(await partFile.exists(), isFalse);
        expect(await File(finalPath).exists(), isFalse);
      },
    );

    test(
      'falls back to backupUrl on same tier when primary baseUrl fails',
      () async {
        const String bvid = 'BV1backup001';
        const String primaryUrl =
            'https://primary.cdn.example.com/audio/low.m4a';
        const String backup1Url =
            'https://backup1.cdn.example.com/audio/b1.m4a';
        const String backup2Url =
            'https://backup2.cdn.example.com/audio/b2.m4a';

        backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
          <String, dynamic>{
            'bandwidth': 32000,
            'baseUrl': primaryUrl,
            'backupUrl': <String>[backup1Url, backup2Url],
          },
          <String, dynamic>{
            'bandwidth': 96000,
            'baseUrl': 'https://primary.cdn.example.com/audio/high.m4a',
          },
        ]);
        backend.audioExceptions[primaryUrl] =
            DioExceptionType.connectionTimeout;
        backend.audioUrlResponses[backup1Url] = const _AudioAttempt(
          statusCode: 502,
          body: <int>[],
        );
        backend.audioUrlResponses[backup2Url] = const _AudioAttempt(
          statusCode: 200,
          body: _defaultAudioBytes,
        );

        final List<AudioFetchEvent> events = await fetcher
            .fetchAudio(bvid, 1)
            .toList();

        final AudioFetchCompleted completed = events
            .whereType<AudioFetchCompleted>()
            .single;
        expect(
          await File(completed.localPath).readAsBytes(),
          _defaultAudioBytes,
        );
        expect(
          backend.audioRequests.map((RequestOptions r) => r.uri.toString()),
          <String>[primaryUrl, backup1Url, backup2Url],
        );
        expect(
          backend.requests.any(
            (RequestOptions r) =>
                r.uri.path == '/x/player/playurl' ||
                r.uri.host == 'www.bilibili.com' ||
                r.uri.host == 'm.bilibili.com',
          ),
          isFalse,
        );
      },
    );

    test('deduplicates candidate URLs across streams and tiers while falling back', () async {
      const String bvid = 'BV1dedup0001';
      const String urlA = 'https://cdn.example.com/audio/a.m4a';
      const String urlB = 'https://cdn.example.com/audio/b.m4a';
      const String urlC = 'https://cdn.example.com/audio/c.m4a';
      const String urlD = 'https://cdn.example.com/audio/d.m4a';

      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': urlA,
          'backupUrl': <String>[urlB],
        },
        <String, dynamic>{
          'bandwidth': 64000,
          'baseUrl': urlB,
          'backupUrl': <String>[urlC],
        },
      ]);
      backend.desktopHtml =
          '<html><script>window.__playinfo__ = ${jsonEncode(_playinfoPayload(<Map<String, dynamic>>[
            <String, dynamic>{
              'bandwidth': 32000,
              'baseUrl': urlA,
              'backupUrl': <String>[urlC, urlD],
            },
          ]))}</script></html>';

      backend.audioUrlResponses[urlA] = const _AudioAttempt(
        statusCode: 502,
        body: <int>[],
      );
      backend.audioUrlResponses[urlB] = const _AudioAttempt(
        statusCode: 502,
        body: <int>[],
      );
      backend.audioUrlResponses[urlC] = const _AudioAttempt(
        statusCode: 502,
        body: <int>[],
      );
      backend.audioUrlResponses[urlD] = const _AudioAttempt(
        statusCode: 200,
        body: _defaultAudioBytes,
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      final AudioFetchCompleted completed = events
          .whereType<AudioFetchCompleted>()
          .single;
      expect(await File(completed.localPath).readAsBytes(), _defaultAudioBytes);
      expect(
        backend.audioRequests.map((RequestOptions r) => r.uri.toString()),
        <String>[urlA, urlB, urlC, urlD],
      );
      expect(
        backend.requests.any(
          (RequestOptions r) => r.uri.host == 'm.bilibili.com',
        ),
        isFalse,
      );
    });

    test('falls back to durl backup_url when durl primary url fails', () async {
      const String bvid = 'BV1durl00001';
      const String durlPrimary =
          'https://cdn.example.com/audio/durl-primary.m4a';
      const String durlBackup = 'https://cdn.example.com/audio/durl-backup.m4a';

      backend.wbiPlayurlPayload = <String, dynamic>{
        'code': 0,
        'data': <String, dynamic>{
          'durl': <Map<String, dynamic>>[
            <String, dynamic>{
              'url': durlPrimary,
              'backup_url': <String>[durlBackup],
            },
          ],
        },
      };
      backend.audioUrlResponses[durlPrimary] = const _AudioAttempt(
        statusCode: 502,
        body: <int>[],
      );
      backend.audioUrlResponses[durlBackup] = const _AudioAttempt(
        statusCode: 200,
        body: _defaultAudioBytes,
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      final AudioFetchCompleted completed = events
          .whereType<AudioFetchCompleted>()
          .single;
      expect(await File(completed.localPath).readAsBytes(), _defaultAudioBytes);
      expect(
        backend.audioRequests.map((RequestOptions r) => r.uri.toString()),
        <String>[durlPrimary, durlBackup],
      );
    });

    test('validates bvid and page on cachedAudioPath and fetchAudio', () async {
      await expectLater(
        () => fetcher.cachedAudioPath('../evil', 1),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        () => fetcher.cachedAudioPath('BV1valid001', 0),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => fetcher.fetchAudio('BV1bad/path', 1),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => fetcher.fetchAudio('BV1valid001', -1),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects plaintext HTTP and untrusted hosts with default allowlist',
        () async {
      final BiliAudioFetcher strictFetcher = BiliAudioFetcher(
        dio: dio,
        cacheDirectoryProvider: () async => tempRoot,
      );
      const String bvid = 'BV1sec00001';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': 'http://upos-sz-mirrorcos.bilivideo.com/audio.m4a',
        },
        <String, dynamic>{
          'bandwidth': 64000,
          'baseUrl': 'https://evil.example.org/audio.m4a',
        },
      ]);

      final List<AudioFetchEvent> events = await strictFetcher
          .fetchAudio(bvid, 1, sessData: 'secret-cookie')
          .toList();

      expect(events.last, isA<AudioFetchFailed>());
      final AudioFetchFailed failed = events.last as AudioFetchFailed;
      expect(failed.message, contains('Untrusted or non-HTTPS audio URL'));
      expect(
        backend.requests.any(
          (RequestOptions r) =>
              r.uri.host.contains('evil.example.org') ||
              r.uri.scheme == 'http',
        ),
        isFalse,
      );
    });

    test('blocks untrusted redirects without forwarding cookies', () async {
      const String bvid = 'BV1redir0001';
      const String startUrl = 'https://cdn.example.com/audio/redir.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{'bandwidth': 32000, 'baseUrl': startUrl},
      ]);
      backend.audioUrlResponses[startUrl] = const _AudioAttempt(
        statusCode: 302,
        body: <int>[],
        headers: <String, List<String>>{
          HttpHeaders.locationHeader: <String>[
            'https://attacker.example.org/steal.m4a',
          ],
        },
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1, sessData: 'top-secret')
          .toList();

      expect(events.last, isA<AudioFetchFailed>());
      expect(
        (events.last as AudioFetchFailed).message,
        contains('Blocked untrusted or non-HTTPS redirect'),
      );
      expect(
        backend.requests.any(
          (RequestOptions r) => r.uri.host == 'attacker.example.org',
        ),
        isFalse,
      );
    });

    test('rejects HTML and JSON error payloads', () async {
      const String bvid = 'BV1html00001';
      const String htmlUrl = 'https://cdn.example.com/audio/error.m4a';
      const String jsonBodyUrl = 'https://cdn.example.com/audio/json-body.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': htmlUrl,
          'backupUrl': <String>[jsonBodyUrl],
        },
      ]);
      backend.audioUrlResponses[htmlUrl] = _AudioAttempt(
        statusCode: 200,
        body: utf8.encode('<html>blocked</html>'),
        headers: const <String, List<String>>{
          HttpHeaders.contentTypeHeader: <String>['text/html; charset=utf-8'],
        },
      );
      backend.audioUrlResponses[jsonBodyUrl] = _AudioAttempt(
        statusCode: 200,
        body: utf8.encode('{"code":-403}'),
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      expect(events.last, isA<AudioFetchFailed>());
      final String message = (events.last as AudioFetchFailed).message;
      expect(message, contains('Content-Type'));
      expect(message, contains('HTML/JSON error page'));
      expect(await File(_cacheFilePath(tempRoot, bvid, 1)).exists(), isFalse);
    });

    test('does not fall back to page 1 cid when requested page is absent',
        () async {
      const String bvid = 'BV1nopage001';
      backend.viewPayload = _viewPayload(1001);
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': 'https://cdn.example.com/audio/wrong-page.m4a',
        },
      ]);

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 2)
          .toList();

      expect(events.last, isA<AudioFetchFailed>());
      expect(
        (events.last as AudioFetchFailed).message,
        contains('Page 2 not found'),
      );
      expect(backend.audioRequests, isEmpty);
    });

    test('restarts download when .part.meta URL fingerprint does not match',
        () async {
      const String bvid = 'BV1meta00001';
      const String newUrl = 'https://cdn.example.com/audio/new.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{'bandwidth': 32000, 'baseUrl': newUrl},
      ]);

      final Directory cacheDir = _cacheDirectory(tempRoot);
      await cacheDir.create(recursive: true);
      final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
      await File('$finalPath.part').writeAsBytes(<int>[1, 2, 3, 4, 5]);
      await File('$finalPath.part.meta').writeAsString(
        jsonEncode(<String, String>{
          'url': 'https://cdn.example.com/audio/old.m4a',
        }),
      );

      backend.audioAttempts.add(
        const _AudioAttempt(statusCode: 200, body: _defaultAudioBytes),
      );

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      expect(events.whereType<AudioFetchCompleted>(), hasLength(1));
      expect(
        _headerValue(backend.audioRequests.single, HttpHeaders.rangeHeader),
        isEmpty,
      );
      expect(await File(finalPath).readAsBytes(), _defaultAudioBytes);
      expect(await File('$finalPath.part.meta').exists(), isFalse);
    });

    test('deletes orphan .part without .part.meta and starts from byte zero',
        () async {
      const String bvid = 'BV1orphan001';
      const String url = 'https://cdn.example.com/audio/orphan.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{'bandwidth': 32000, 'baseUrl': url},
      ]);

      final Directory cacheDir = _cacheDirectory(tempRoot);
      await cacheDir.create(recursive: true);
      final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
      await File('$finalPath.part').writeAsBytes(<int>[1, 2, 3, 4]);

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      expect(events.whereType<AudioFetchCompleted>(), hasLength(1));
      expect(
        _headerValue(backend.audioRequests.single, HttpHeaders.rangeHeader),
        isEmpty,
      );
      expect(await File(finalPath).readAsBytes(), _defaultAudioBytes);
    });

    test('does not preserve stale ETag after HTTP 416 resets the download',
        () async {
      const String bvid = 'BV1etag00001';
      const String url = 'https://cdn.example.com/audio/etag-reset.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{'bandwidth': 32000, 'baseUrl': url},
      ]);

      final Directory cacheDir = _cacheDirectory(tempRoot);
      await cacheDir.create(recursive: true);
      final String finalPath = _cacheFilePath(tempRoot, bvid, 1);
      final File metaFile = File('$finalPath.part.meta');
      await File('$finalPath.part').writeAsBytes(<int>[1, 2, 3, 4, 5]);
      await metaFile.writeAsString(
        jsonEncode(<String, String>{'url': url, 'etag': '"stale-etag"'}),
      );

      backend.audioAttempts.add(
        const _AudioAttempt(statusCode: 416, body: <int>[]),
      );
      backend.audioAttempts.add(
        const _AudioAttempt(statusCode: 200, body: _defaultAudioBytes),
      );

      Map<String, dynamic>? metaDuring200;
      await for (final AudioFetchEvent event in fetcher.fetchAudio(bvid, 1)) {
        if (event is AudioFetchProgress &&
            event.receivedBytes > 0 &&
            metaFile.existsSync()) {
          metaDuring200 =
              jsonDecode(metaFile.readAsStringSync()) as Map<String, dynamic>;
        }
      }

      expect(metaDuring200, isNotNull);
      expect(metaDuring200!.containsKey('etag'), isFalse);
      expect(await File(finalPath).readAsBytes(), _defaultAudioBytes);
    });

    test('cancels response streams on redirects and disallowed content types',
        () async {
      const String bvid = 'BV1stream001';
      const String redirUrl = 'https://cdn.example.com/audio/redir-cancel.m4a';
      const String htmlUrl = 'https://cdn.example.com/audio/html-cancel.m4a';
      backend.wbiPlayurlPayload = _playinfoPayload(<Map<String, dynamic>>[
        <String, dynamic>{
          'bandwidth': 32000,
          'baseUrl': redirUrl,
          'backupUrl': <String>[htmlUrl],
        },
      ]);
      int canceledStreams = 0;
      backend.customAudioResponses[redirUrl] = () {
        final Stream<Uint8List> stream = Stream<Uint8List>.multi((
          MultiStreamController<Uint8List> controller,
        ) {
          controller.onCancel = () {
            canceledStreams++;
          };
        });
        return ResponseBody(
          stream,
          302,
          headers: <String, List<String>>{
            HttpHeaders.locationHeader: <String>[
              'https://evil.example.org/steal.m4a',
            ],
          },
        );
      };
      backend.customAudioResponses[htmlUrl] = () {
        final Stream<Uint8List> stream = Stream<Uint8List>.multi((
          MultiStreamController<Uint8List> controller,
        ) {
          controller.onCancel = () {
            canceledStreams++;
          };
        });
        return ResponseBody(
          stream,
          200,
          headers: <String, List<String>>{
            HttpHeaders.contentTypeHeader: <String>['text/html'],
          },
        );
      };

      final List<AudioFetchEvent> events = await fetcher
          .fetchAudio(bvid, 1)
          .toList();

      expect(events.last, isA<AudioFetchFailed>());
      expect(canceledStreams, 2);
    });

    test('cancelling during SPI cookie fetch aborts without tier requests',
        () async {
      backend.cancelSpi = true;

      final List<Object> errors = <Object>[];
      final StreamSubscription<AudioFetchEvent> sub = fetcher
          .fetchAudio('BV1cancel001', 1, sessData: 'sess')
          .listen((_) {}, onError: errors.add);
      await backend.spiStarted.future;
      await sub.cancel();
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(errors, isEmpty);
      expect(
        backend.requests.map((RequestOptions r) => r.uri.path),
        <String>['/x/frontend/finger/spi'],
      );
    });
  });
}

final class _AudioAttempt {
  const _AudioAttempt({
    required this.statusCode,
    required this.body,
    this.totalBytes,
    this.contentRange,
    this.headers,
  });

  final int statusCode;
  final List<int> body;
  final int? totalBytes;
  final String? contentRange;
  final Map<String, List<String>>? headers;
}

final class _FakeBili implements HttpClientAdapter {
  final List<RequestOptions> requests = <RequestOptions>[];
  final List<_AudioAttempt> audioAttempts = <_AudioAttempt>[];
  final Map<String, DioExceptionType> audioExceptions =
      <String, DioExceptionType>{};
  final Map<String, _AudioAttempt> audioUrlResponses =
      <String, _AudioAttempt>{};
  final Map<String, ResponseBody Function()> customAudioResponses =
      <String, ResponseBody Function()>{};
  final Completer<void> spiStarted = Completer<void>();
  bool cancelSpi = false;

  Map<String, dynamic> spiPayload = _spiPayload();
  Map<String, dynamic> viewPayload = _viewPayload(1001);
  Map<String, dynamic> navPayload = _navPayload();
  Map<String, dynamic> wbiPlayurlPayload = <String, dynamic>{
    'code': -404,
    'message': 'not found',
  };
  Map<String, dynamic> legacyPlayurlPayload = _emptyPlayurlPayload();
  String desktopHtml = '<html></html>';
  String mobileHtml = '<html></html>';

  List<RequestOptions> get audioRequests {
    return requests
        .where(
          (RequestOptions request) =>
              request.uri.host.endsWith('cdn.example.com'),
        )
        .toList();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final Uri uri = options.uri;

    switch (uri.path) {
      case '/x/frontend/finger/spi':
        if (cancelSpi) {
          if (!spiStarted.isCompleted) {
            spiStarted.complete();
          }
          if (cancelFuture != null) {
            await cancelFuture;
          }
          throw DioException.requestCancelled(
            requestOptions: options,
            reason: 'cancelled',
          );
        }
        return _jsonResponse(spiPayload);
      case '/x/web-interface/view':
        return _jsonResponse(viewPayload);
      case '/x/web-interface/nav':
        return _jsonResponse(navPayload);
      case '/x/player/wbi/playurl':
        return _jsonResponse(wbiPlayurlPayload);
      case '/x/player/playurl':
        return _jsonResponse(legacyPlayurlPayload);
    }

    if (uri.host == 'www.bilibili.com') {
      return _htmlResponse(desktopHtml);
    }
    if (uri.host == 'm.bilibili.com') {
      return _htmlResponse(mobileHtml);
    }
    if (uri.host.endsWith('cdn.example.com')) {
      final String url = uri.toString();
      final ResponseBody Function()? custom = customAudioResponses[url];
      if (custom != null) {
        return custom();
      }
      final DioExceptionType? errorType = audioExceptions[url];
      if (errorType != null) {
        throw DioException(requestOptions: options, type: errorType);
      }
      return _audioResponse(options, override: audioUrlResponses[url]);
    }
    throw StateError('Unexpected request in test backend: $uri');
  }

  @override
  void close({bool force = false}) {}

  ResponseBody _audioResponse(
    RequestOptions options, {
    _AudioAttempt? override,
  }) {
    final _AudioAttempt attempt =
        override ??
        (audioAttempts.isNotEmpty
            ? audioAttempts.removeAt(0)
            : const _AudioAttempt(statusCode: 200, body: _defaultAudioBytes));

    final Map<String, List<String>> headers = <String, List<String>>{
      HttpHeaders.contentLengthHeader: <String>['${attempt.body.length}'],
      ...?attempt.headers,
    };
    if (attempt.contentRange != null) {
      headers[HttpHeaders.contentRangeHeader] = <String>[attempt.contentRange!];
    } else if (attempt.statusCode == 206) {
      final int offset = _rangeOffset(options);
      final int totalBytes = attempt.totalBytes ?? offset + attempt.body.length;
      headers[HttpHeaders.contentRangeHeader] = <String>[
        'bytes $offset-${offset + attempt.body.length - 1}/$totalBytes',
      ];
    }

    return ResponseBody.fromBytes(
      attempt.body,
      attempt.statusCode,
      headers: headers,
    );
  }
}

int _rangeOffset(RequestOptions options) {
  final String range = _headerValue(options, HttpHeaders.rangeHeader);
  final RegExpMatch? match = RegExp(r'^bytes=(\d+)-$').firstMatch(range);
  if (match == null) {
    return 0;
  }
  return int.parse(match.group(1)!);
}

String _headerValue(RequestOptions request, String name) {
  final Object? value = request.headers[name];
  if (value == null) {
    return '';
  }
  return value.toString();
}

Directory _cacheDirectory(Directory root) {
  return Directory('${root.path}/ak_cet4_audio');
}

String _cacheFilePath(Directory root, String bvid, int page) {
  return '${root.path}/ak_cet4_audio/${bvid}_p$page.m4a';
}

ResponseBody _jsonResponse(Map<String, dynamic> payload) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    200,
    headers: <String, List<String>>{
      HttpHeaders.contentTypeHeader: <String>['application/json'],
    },
  );
}

ResponseBody _htmlResponse(String html) {
  return ResponseBody.fromString(
    html,
    200,
    headers: <String, List<String>>{
      HttpHeaders.contentTypeHeader: <String>['text/html; charset=utf-8'],
    },
  );
}

Map<String, dynamic> _spiPayload() {
  return <String, dynamic>{
    'code': 0,
    'data': <String, dynamic>{'b_3': 'mock-buvid3', 'b_4': 'mock-buvid4'},
  };
}

Map<String, dynamic> _viewPayload(int cid) {
  return <String, dynamic>{
    'code': 0,
    'data': <String, dynamic>{
      'cid': cid,
      'pages': <dynamic>[
        <String, dynamic>{'page': 1, 'cid': cid},
      ],
    },
  };
}

Map<String, dynamic> _navPayload() {
  return <String, dynamic>{
    'code': 0,
    'data': <String, dynamic>{
      'wbi_img': <String, dynamic>{
        'img_url': 'https://i0.hdslb.com/bfs/wbi/$_imgKey.png',
        'sub_url': 'https://i0.hdslb.com/bfs/wbi/$_subKey.png',
      },
    },
  };
}

Map<String, dynamic> _emptyPlayurlPayload() {
  return <String, dynamic>{
    'code': 0,
    'data': <String, dynamic>{
      'dash': <String, dynamic>{'audio': <dynamic>[]},
    },
  };
}

Map<String, dynamic> _playinfoPayload(List<Map<String, dynamic>> audio) {
  return <String, dynamic>{
    'code': 0,
    'data': <String, dynamic>{
      'dash': <String, dynamic>{'audio': audio},
    },
  };
}
