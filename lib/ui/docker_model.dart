/// What the "Volume" tab knows about Docker, read from the answers of its API.
///
/// Pure functions and values, without Flutter imports, like volume_model.dart.
/// docker_socket.dart does the asking.
library;

import 'dart:math' as math;

/// What `docker system df` would say, read from the Docker socket instead so
/// that nothing can start OrbStack, in bytes. These numbers are stored with
/// the measurement; names of images never are.
class DockerUsage {
  const DockerUsage({
    required this.unusedImages,
    required this.buildCache,
    this.danglingImages = 0,
    this.unusedVolumes = 0,
    this.volumeCount = 0,
  });

  factory DockerUsage.fromJson(Map<String, dynamic> json) => DockerUsage(
    unusedImages: json['images'] as int,
    unusedVolumes: json['volumes'] as int,
    volumeCount: json['volumeCount'] as int? ?? 0,
    buildCache: json['build'] as int,
    danglingImages: json['dangling'] as int? ?? 0,
  );

  /// What the images without a container hold of their own, except those of
  /// [DockerState.smallImages].
  final int unusedImages;

  /// The part of [unusedImages] without any name: what `docker image prune`
  /// removes with its default filter.
  final int danglingImages;

  /// What `docker builder prune` removes with its default filter.
  final int buildCache;

  /// Volumes without a container. They are only ever shown: having no
  /// container right now does not make them worthless.
  final int unusedVolumes;
  final int volumeCount;

  /// What the tab can clear of Docker, and so the number of its row.
  int get clearable => unusedImages + buildCache;

  /// What the button of the Docker row frees, and says.
  int get prunable => danglingImages + buildCache;

  Map<String, dynamic> toJson() => {
    'images': unusedImages,
    'volumes': unusedVolumes,
    'volumeCount': volumeCount,
    'build': buildCache,
    'dangling': danglingImages,
  };
}

/// One image with a name that no container uses.
class DockerImage {
  const DockerImage({
    required this.id,
    required this.names,
    required this.ownBytes,
    this.created,
  });

  final String id;

  /// Every name, as Docker says it: "postgres:17", or "tool@sha256:..." for
  /// an image that was pulled by its digest. Never empty.
  final List<String> names;

  /// What only this image holds. Its full size would promise too much:
  /// layers that other images use as well stay.
  final int ownBytes;

  /// When it was built, by whoever built it; null when it does not say.
  final DateTime? created;

  bool get hasTag => names.any(_isTagged);

  /// The one name to call it by. A digest says nothing to anybody, so it is
  /// left out here; the dialog has the names in full.
  String get title =>
      names.firstWhere(_isTagged, orElse: () => names.first).split('@').first;

  static bool _isTagged(String name) => !name.contains('@');
}

/// Below this an image is not worth a button: nearly all of its data is
/// shared with other images and would stay.
const int smallImage = 10 * 1000 * 1000;

/// What one answer of /system/df says.
class DockerState {
  const DockerState({
    required this.usage,
    this.images = const [],
    this.smallImages = 0,
    this.totalBytes,
  });

  final DockerUsage usage;

  /// The images that can be deleted one by one, largest first.
  final List<DockerImage> images;

  /// How many more there are with less than [smallImage] of their own.
  final int smallImages;

  /// What all images hold together, everything shared counted once. The
  /// difference tells what deleting one really freed.
  final int? totalBytes;
}

/// The answer of the Docker API's /system/df. An image counts as unused when
/// no container exists for it, running or stopped.
///
/// Null when the answer has none of the lists: that is another API, not a
/// Docker without images.
DockerState? dockerStateOfSystemDf(Map<String, dynamic> body) {
  if (!['Images', 'Volumes', 'BuildCache'].any(body.containsKey)) return null;
  final containers = dockerContainersOf(body['Containers']);
  final images = <DockerImage>[];
  var smallImages = 0;
  var dangling = 0;
  for (final json in _objectsOf(body['Images'])) {
    final id = json['Id'] as String? ?? '';
    final names = dockerNamesOf(json);
    // -1 is Docker's word for not known, and what nobody knows is not
    // offered. The count misses containers from before Docker kept images in
    // containerd, and those that only mount an image, hence the second look.
    if (json['Containers'] != 0) continue;
    if (containers.any((container) => container.uses(id, names))) continue;
    final size = json['Size'];
    final shared = json['SharedSize'];
    if (size is! int || shared is! int || size < 0 || shared < 0) continue;
    final own = math.max(0, size - shared);
    if (names.isEmpty) {
      dangling += own;
    } else if (own < smallImage) {
      smallImages++;
    } else if (names.every(isDockerName)) {
      images.add(
        DockerImage(
          id: id,
          names: names,
          ownBytes: own,
          created: _createdOf(json['Created']),
        ),
      );
    }
  }
  images.sort((a, b) {
    final bySize = b.ownBytes.compareTo(a.ownBytes);
    return bySize != 0 ? bySize : a.title.compareTo(b.title);
  });

  var volumes = 0;
  var volumeCount = 0;
  for (final volume in _objectsOf(body['Volumes'])) {
    final usage = volume['UsageData'];
    if (usage is! Map<String, dynamic> || usage['RefCount'] != 0) continue;
    volumeCount++;
    final size = (usage['Size'] as num? ?? 0).toInt();
    if (size > 0) volumes += size;
  }

  var build = 0;
  for (final cache in _objectsOf(body['BuildCache'])) {
    if (cache['InUse'] == true || cache['Shared'] == true) continue;
    // The prune leaves these to its option "all", which is never used.
    if (const {'internal', 'frontend'}.contains(cache['Type'])) continue;
    final size = (cache['Size'] as num? ?? 0).toInt();
    if (size > 0) build += size;
  }

  return DockerState(
    usage: DockerUsage(
      unusedImages: images.fold(dangling, (sum, image) => sum + image.ownBytes),
      danglingImages: dangling,
      buildCache: build,
      unusedVolumes: volumes,
      volumeCount: volumeCount,
    ),
    images: images,
    smallImages: smallImages,
    totalBytes: (body['LayersSize'] as num?)?.toInt(),
  );
}

/// The names of one image in a list of Docker; empty for one without a name.
List<String> dockerNamesOf(Map<String, dynamic> image) => switch (image) {
  {'RepoTags': final List<dynamic> names} => [
    for (final name in names)
      if (name is String && !name.startsWith('<none>')) name,
  ],
  _ => const [],
};

/// Whether [name] is written as Docker writes the names of images. They end
/// up in the address of a request that deletes, so one that could lead
/// anywhere else is not even offered.
bool isDockerName(String name) =>
    _dockerName.hasMatch(name) &&
    name
        .split('/')
        .every((part) => part.isNotEmpty && part != '.' && part != '..');
final RegExp _dockerName = RegExp(
  r'^[a-zA-Z0-9\[][a-zA-Z0-9._:/\[\]-]*(@[a-z0-9]+:[0-9a-f]{32,})?$',
);

/// Images made to be the same on every build carry a date long before
/// Docker, which says nothing.
DateTime? _createdOf(Object? seconds) {
  if (seconds is! int) return null;
  final created = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  return created.year < 2013 ? null : created;
}

/// One container, running or not, and what it needs of the images.
class DockerContainer {
  const DockerContainer({
    required this.name,
    required this.imageId,
    this.mountedImages = const [],
  });

  final String name;
  final String imageId;

  /// Images it mounts beside the one it runs from, in the words of whoever
  /// started it: a name, or the beginning of an id.
  final List<String> mountedImages;

  /// Whether it needs the image with [id] and [names].
  bool uses(String id, Iterable<String> names) =>
      imageId == id ||
      mountedImages.any((mounted) {
        final hash = id.split(':').last;
        final prefix = mounted.replaceFirst('sha256:', '');
        return prefix.length >= 4 && hash.startsWith(prefix) ||
            names.any((name) => _plainName(name) == _plainName(mounted));
      });

  /// "docker.io/library/postgres" and "postgres:latest" are one image.
  static String _plainName(String name) {
    final short = name
        .replaceFirst(RegExp('^(index\\.)?docker\\.io/'), '')
        .replaceFirst(RegExp('^library/'), '');
    return short.split('/').last.contains(RegExp('[:@]'))
        ? short
        : '$short:latest';
  }
}

/// The containers in an answer of /containers/json, or in the list that
/// /system/df has of them.
List<DockerContainer> dockerContainersOf(Object? json) => [
  for (final container in _objectsOf(json))
    DockerContainer(
      name: switch (container) {
        {'Names': [final String name, ...]} => name.replaceFirst('/', ''),
        {'Id': final String id} => id.substring(0, math.min(12, id.length)),
        _ => '?',
      },
      imageId: container['ImageID'] as String? ?? '',
      mountedImages: [
        for (final mount in _objectsOf(container['Mounts']))
          if (mount case {'Type': 'image', 'Name': final String name}) name,
      ],
    ),
];

Iterable<Map<String, dynamic>> _objectsOf(Object? list) =>
    list is List ? list.whereType<Map<String, dynamic>>() : const [];
