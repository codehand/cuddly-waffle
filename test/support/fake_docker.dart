import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// One image of a [FakeDocker].
class FakeImage {
  FakeImage(this.names, {required this.own, this.shared = 0, String? id})
    : id = id ?? idOf(names.isEmpty ? '$own' : names.first);

  /// An id that looks like one, the same every time.
  static String idOf(String seed) =>
      'sha256:${[for (var i = 0; i < 64; i++) ((seed.hashCode >> (i % 24)) + i * 7).toUnsigned(4).toRadixString(16)].join()}';

  final String id;
  List<String> names;
  final int own;
  final int shared;
}

/// A made-up Docker on a unix socket. It writes down every request as it
/// came in, so that a test can prove which ones were made, and keeps images
/// the way Docker 29 does with its containerd store:
///
/// - A name that is not the last one goes without a look at any container.
/// - The last tag of a repository takes the digest name of it along.
/// - The last name takes the image along, unless a container needs it.
class FakeDocker {
  FakeDocker._(this.socket, this._server);

  final String socket;
  final HttpServer _server;

  /// "DELETE /images/a%2Fb:1", in order.
  final List<String> requests = [];
  Iterable<String> get changes =>
      requests.where((request) => !request.startsWith('GET '));

  final List<FakeImage> images = [];

  /// Containers as /containers/json lists them.
  final List<Map<String, Object?>> containers = [];
  int buildCache = 0;

  /// Runs before a request is answered: the world may change in between.
  void Function(String request)? beforeAnswering;

  /// The requests that never get an answer, and those that fail.
  bool Function(String request) hangsOn = (_) => false;
  int? Function(String request) failsOn = (_) => null;

  static Future<FakeDocker> start(Directory folder) async {
    final socket = '${folder.path}/docker.sock';
    final docker = FakeDocker._(
      socket,
      await HttpServer.bind(
        InternetAddress(socket, type: InternetAddressType.unix),
        0,
      ),
    );
    addTearDown(docker.stop);
    docker._server.listen(docker._answer);
    return docker;
  }

  Future<void> stop() => _server.close(force: true);

  void addContainer(String name, {required String imageId}) => containers.add({
    'Id': '${name.hashCode.toRadixString(16).padLeft(12, '0')}ffff',
    'Names': ['/$name'],
    'ImageID': imageId,
    'State': 'exited',
    'Mounts': <Object>[],
  });

  Future<void> _answer(HttpRequest request) async {
    final line = '${request.method} ${request.uri}';
    requests.add(line);
    beforeAnswering?.call(line);
    if (hangsOn(line)) return;
    final (status, body) = switch (failsOn(line)) {
      final status? => (status, {'message': 'made-up trouble'}),
      null => _reply(request.method, request.uri),
    };
    request.response.statusCode = status;
    request.response.write(jsonEncode(body));
    await request.response.close();
  }

  (int, Object) _reply(String method, Uri uri) {
    switch ('$method ${uri.path}') {
      case 'GET /system/df':
        return (
          200,
          {
            'LayersSize': images.fold<int>(
              7777, // What all of them share.
              (sum, image) => sum + image.own,
            ),
            'Images': [
              for (final image in images)
                {
                  ..._summaryOf(image),
                  'Containers': _usersOf(image).length,
                  'Size': image.own + image.shared,
                  'SharedSize': image.shared,
                },
            ],
            'Containers': containers,
            'Volumes': <Object>[],
            'BuildCache': [
              {'InUse': false, 'Shared': false, 'Size': buildCache},
            ],
          },
        );
      case 'GET /images/json':
        return (200, [for (final image in images) _summaryOf(image)]);
      case 'GET /containers/json' when uri.query == 'all=1':
        return (200, containers);
      case 'POST /images/prune':
        return (200, {'ImagesDeleted': null, 'SpaceReclaimed': 111});
      case 'POST /build/prune':
        return (200, {'CachesDeleted': null, 'SpaceReclaimed': 222});
    }
    if (method == 'DELETE' &&
        uri.path.startsWith('/images/') &&
        !uri.hasQuery) {
      return _delete(Uri.decodeComponent(uri.path.substring(8)));
    }
    return (400, {'message': 'nobody should ask for this'});
  }

  (int, Object) _delete(String name) {
    final image = images
        .where((image) => image.names.contains(name))
        .firstOrNull;
    if (image == null) return (404, {'message': 'No such image: $name'});
    final repository = _repositoryOf(name);
    final sameRepository = image.names.where(
      (other) => _repositoryOf(other) == repository,
    );
    final going = {
      name,
      if (sameRepository.every((n) => n == name || n.contains('@')))
        ...sameRepository,
    };
    if (going.length == image.names.length) {
      if (_usersOf(image).firstOrNull case final user?) {
        final id = (user['Id']! as String).substring(0, 12);
        return (409, {'message': 'container $id is using its image'});
      }
      images.remove(image);
    }
    image.names = [
      for (final name in image.names)
        if (!going.contains(name)) name,
    ];
    return (
      200,
      [
        for (final name in going) {'Untagged': name},
        if (image.names.isEmpty) {'Deleted': image.id},
      ],
    );
  }

  static String _repositoryOf(String name) {
    if (name.contains('@')) return name.split('@').first;
    return name.substring(0, name.lastIndexOf(':'));
  }

  Iterable<Map<String, Object?>> _usersOf(FakeImage image) =>
      containers.where((container) => container['ImageID'] == image.id);

  static Map<String, Object?> _summaryOf(FakeImage image) => {
    'Id': image.id,
    'RepoTags': image.names,
    'Created': 1780000000,
  };
}
