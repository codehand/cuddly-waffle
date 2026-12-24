import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../ui/docker_model.dart';

/// The Docker API on one unix socket. Every request this app can make to
/// Docker stands in this file: reading, the two prunes, and deleting one
/// image by one of its names. There is none that changes a volume, a
/// container or a network, and none that forces anything.
///
/// Never through the docker command: OrbStack's shim starts the whole
/// machine for it, and this must never start anything.
class DockerSocket {
  const DockerSocket(this.path, {this.changeLimit = defaultChangeLimit});

  final String path;

  /// How long one request that deletes something may take.
  final Duration changeLimit;

  static const Duration defaultChangeLimit = Duration(minutes: 2);
  static const Duration _connectLimit = Duration(seconds: 2);
  static const Duration _readLimit = Duration(seconds: 5);

  /// What Docker holds; null without a sound answer.
  Future<DockerState?> readState() async {
    try {
      final (status, json) = await _ask('GET', ['system', 'df'], _readLimit);
      return status == HttpStatus.ok && json is Map<String, dynamic>
          ? dockerStateOfSystemDf(json)
          : null;
    } catch (_) {
      return null;
    }
  }

  /// The names every image has right now, by the id of the image. Throws
  /// without a sound answer.
  Future<Map<String, List<String>>> readNames() async {
    final list = await _readList(['images', 'json']);
    return {
      for (final image in list.cast<Map<String, dynamic>>())
        image['Id'] as String: dockerNamesOf(image),
    };
  }

  /// Every container, the stopped ones too. Throws without a sound answer.
  Future<List<DockerContainer>> readContainers() async => dockerContainersOf(
    await _readList(['containers', 'json'], query: {'all': '1'}),
  );

  /// Deletes the image called [name], or takes only this name away while it
  /// has others, and answers with the HTTP status. Docker refuses with 409
  /// while a container needs the image: this never asks it to be forced.
  /// Throws when Docker does not answer.
  Future<int> deleteImage(String name) async {
    if (!isDockerName(name)) throw ArgumentError('not a name of an image');
    final (status, _) = await _ask('DELETE', ['images', name], changeLimit);
    return status;
  }

  /// What `docker image prune` and `docker builder prune` do, by the API's
  /// own defaults: images without a name and unused build cache. Answers
  /// with the bytes Docker says it freed, or null after any trouble.
  Future<int?> prune() async {
    try {
      var sum = 0;
      for (final what in ['images', 'build']) {
        final (status, json) = await _ask('POST', [what, 'prune'], changeLimit);
        if (status != HttpStatus.ok) throw HttpException('answered $status');
        final freed = (json as Map<String, dynamic>)['SpaceReclaimed'];
        sum += (freed as num? ?? 0).toInt();
      }
      return sum;
    } catch (_) {
      return null;
    }
  }

  Future<List<dynamic>> _readList(
    List<String> segments, {
    Map<String, String>? query,
  }) async {
    final (status, json) = await _ask(
      'GET',
      segments,
      _readLimit,
      query: query,
    );
    if (status != HttpStatus.ok) throw HttpException('answered $status');
    return json as List<dynamic>;
  }

  /// One request and its answer. Throws when Docker cannot be reached, takes
  /// longer than [limit], or answers with something else than JSON.
  ///
  /// Each of [segments] is escaped as one step of the path, so that nothing
  /// in the name of an image can lead to another path.
  Future<(int, Object?)> _ask(
    String method,
    List<String> segments,
    Duration limit, {
    Map<String, String>? query,
  }) async {
    final client = HttpClient();
    client.connectionFactory = (uri, proxyHost, proxyPort) =>
        Socket.startConnect(
          InternetAddress(path, type: InternetAddressType.unix),
          0,
        );
    try {
      final request = await client
          .openUrl(
            method,
            Uri(
              scheme: 'http',
              host: 'docker',
              pathSegments: segments,
              queryParameters: query,
            ),
          )
          .timeout(_connectLimit);
      final response = await request.close().timeout(limit);
      final body = await response.transform(utf8.decoder).join().timeout(limit);
      return (response.statusCode, body.isEmpty ? null : jsonDecode(body));
    } finally {
      client.close(force: true);
    }
  }
}
