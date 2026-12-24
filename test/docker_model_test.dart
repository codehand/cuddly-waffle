import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:cuddly_waffle/ui/docker_model.dart';
import 'package:cuddly_waffle/ui/volume_strings.dart';

const digest =
    'sha256:0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

/// One image in an answer of /system/df.
Map<String, Object?> image(
  List<String>? names, {
  String id = 'sha256:aaaa',
  Object? containers = 0,
  int own = 40000000,
  int shared = 0,
  int created = 1780000000,
}) => {
  'Id': id,
  'RepoTags': names,
  'Containers': containers,
  'Size': own + shared,
  'SharedSize': shared,
  'Created': created,
};

DockerState stateOf(
  List<Map<String, Object?>> images, {
  List<Map<String, Object?>> containers = const [],
}) => dockerStateOfSystemDf({'Images': images, 'Containers': containers})!;

List<String> titlesOf(DockerState state) => [
  for (final image in state.images) image.title,
];

void main() {
  group('the numbers', () {
    test('count what can be cleared, and keep the volumes apart', () {
      final body =
          jsonDecode('''
{
  "LayersSize": 123456789,
  "Images": [
    {"Id": "sha256:1", "Containers": 0, "Size": 50000000,
     "SharedSize": 10000000, "RepoTags": ["<none>:<none>"]},
    {"Id": "sha256:2", "Containers": 0, "Size": 20000000, "SharedSize": 0,
     "RepoTags": ["myapp:latest"]},
    {"Id": "sha256:3", "Containers": 2, "Size": 90000000, "SharedSize": 0,
     "RepoTags": ["postgres:16"]},
    {"Id": "sha256:4", "Containers": 0, "Size": 800, "SharedSize": 800,
     "RepoTags": []}
  ],
  "Volumes": [
    {"UsageData": {"RefCount": 0, "Size": 300}},
    {"UsageData": {"RefCount": 1, "Size": 7000}},
    {"UsageData": {"RefCount": 0, "Size": -1}},
    {"UsageData": {"RefCount": -1, "Size": -1}}
  ],
  "BuildCache": [
    {"Type": "regular", "InUse": false, "Shared": false, "Size": 50},
    {"Type": "regular", "InUse": false, "Shared": true, "Size": 70},
    {"Type": "regular", "InUse": true, "Shared": false, "Size": 60},
    {"Type": "internal", "InUse": false, "Shared": false, "Size": 80},
    {"Type": "frontend", "InUse": false, "Shared": false, "Size": 90}
  ]
}
''')
              as Map<String, dynamic>;
      final state = dockerStateOfSystemDf(body)!;
      final usage = state.usage;
      expect(usage.unusedImages, 60000000);
      expect(usage.buildCache, 50, reason: 'what the default prune takes');
      expect(usage.clearable, 60000050, reason: 'the number of the row');
      expect(usage.unusedVolumes, 300);
      expect(usage.volumeCount, 2);
      // Only the image without a name goes with the build cache.
      expect(usage.danglingImages, 40000000);
      expect(usage.prunable, 40000050);
      expect(state.totalBytes, 123456789);
    });

    test('of the row are those of its buttons, with nothing left over', () {
      final state = stateOf([
        image(null, own: 30000000),
        image(['a:1'], own: 40000000, shared: 900000000),
        image(['b:1'], own: 9000000, shared: 900000000),
      ]);
      final byButtons = state.images.fold(
        state.usage.prunable,
        (sum, image) => sum + image.ownBytes,
      );
      expect(state.usage.clearable, byButtons);
      expect(byButtons, 70000000);
    });

    test('an image known only by its digest has a name, so it stays', () {
      final usage = stateOf([
        image(['example/tool@$digest']),
        image(null, own: 90),
      ]).usage;
      expect(usage.unusedImages, 40000090);
      expect(usage.prunable, 90, reason: 'the dialog names this number');
    });

    test('a Docker with nothing in it is zero, another API is no answer', () {
      final state = dockerStateOfSystemDf(const {
        'Images': null,
        'Volumes': <Object>[],
      })!;
      expect(state.usage.clearable, 0);
      expect(state.usage.prunable, 0);
      expect(state.usage.volumeCount, 0);
      expect(state.images, isEmpty);
      expect(state.totalBytes, isNull);
      expect(dockerStateOfSystemDf(const {'message': 'gone'}), isNull);
    });

    test('are never said as a part of zero', () {
      DockerUsage usage({int images = 0, int dangling = 0, int build = 0}) =>
          DockerUsage(
            unusedImages: images,
            danglingImages: dangling,
            buildCache: build,
          );
      expect(
        VolumeStrings.dockerSummary(usage(images: 5000000, build: 7000000)),
        'Image không dùng ≈5 MB · bộ đệm build ≈7 MB',
      );
      for (final single in [usage(images: 5000000), usage(build: 7000000)]) {
        expect(
          VolumeStrings.dockerSummary(single),
          isNull,
          reason: 'the row has this number already',
        );
      }
      for (final usage in [
        usage(images: 5000000, dangling: 5000000),
        usage(build: 7000000),
        usage(images: 5000000, dangling: 5000000, build: 7000000),
      ]) {
        for (final words in [
          ?VolumeStrings.dockerSummary(usage),
          VolumeStrings.dockerPruneMeaning(usage),
          VolumeStrings.dockerConfirmBody(usage),
        ]) {
          expect(words, isNot(contains('≈0')));
          expect(
            words.toLowerCase().contains('bộ đệm build'),
            usage.buildCache > 0,
          );
        }
        expect(
          VolumeStrings.dockerPruneMeaning(usage).contains('không có tên'),
          usage.danglingImages > 0,
        );
      }
    });
  });

  group('the list of images', () {
    test('comes by own size, largest first, not by full size', () {
      final state = stateOf([
        image(['shares-a-lot:1'], own: 12000000, shared: 2500000000),
        image(['large:1'], own: 700000000),
        image(['middle:1'], own: 60000000, shared: 1),
      ]);
      expect(titlesOf(state), ['large:1', 'middle:1', 'shares-a-lot:1']);
      expect(state.images.last.ownBytes, 12000000);
    });

    test('leaves out and counts what would hardly free anything', () {
      final state = stateOf([
        image(['worth-it:1'], own: smallImage),
        image(['shared:1'], own: smallImage - 1, shared: 2500000000),
        image(['nothing-own:1'], own: 0, shared: 2500000000),
        image(null, own: 5), // Goes with the other button, whatever its size.
      ]);
      expect(titlesOf(state), ['worth-it:1']);
      expect(state.smallImages, 2);
    });

    test('never has an image with a container, however that shows', () {
      final running = {
        'Names': ['/web'],
        'ImageID': 'sha256:bbbb',
      };
      final reading = {
        'Names': ['/reader'],
        'ImageID': 'sha256:other',
        'Mounts': [
          {'Type': 'image', 'Name': 'data', 'Source': '/somewhere'},
          {'Type': 'volume', 'Name': 'free', 'Source': '/elsewhere'},
        ],
      };
      final state = stateOf(
        [
          image(['counted:1'], containers: 1),
          image(['unknown:1'], containers: -1),
          image(['missing:1'], containers: null),
          // Docker counts 0 for a container from before it used containerd.
          image(['uncounted:1'], id: 'sha256:bbbb'),
          image(['data:latest'], id: 'sha256:cccc'),
          image(['free:latest'], id: 'sha256:dddd'),
        ],
        containers: [running, reading],
      );
      expect(titlesOf(state), ['free:latest']);
      expect(state.smallImages, 0);
    });

    test('never has one whose size Docker does not know', () {
      final state = stateOf([
        {
          ...image(['a:1']),
          'SharedSize': -1,
        },
        {
          ...image(['b:1']),
          'Size': -1,
        },
      ]);
      expect(state.images, isEmpty);
      expect(state.usage.unusedImages, 0);
    });

    test('calls an image by a tag when it has one', () {
      final both = stateOf([
        image(['team/tool@$digest', 'team/tool:2', 'tool:latest']),
      ]).images.single;
      expect(both.title, 'team/tool:2');
      expect(both.hasTag, isTrue);
      expect(both.names, hasLength(3));

      final digestOnly = stateOf([
        image(['localhost:5000/team/tool@$digest']),
      ]).images.single;
      expect(digestOnly.title, 'localhost:5000/team/tool');
      expect(digestOnly.hasTag, isFalse);
    });

    test('has only names that are safe in the address of a request', () {
      for (final name in [
        'postgres:17',
        'ghcr.io/Org/tool_x/sub-y:V1.2.3-rc.1',
        'localhost:5000/tool:1',
        '[2001:db8::1]:5000/tool:1',
        'tool:1..2',
        'team/tool@$digest',
      ]) {
        expect(isDockerName(name), isTrue, reason: name);
      }
      for (final name in [
        '',
        '/',
        '..',
        'a//b:1',
        'a/../containers/web',
        '../containers/web',
        'a/./b',
        'tool:1?force=1',
        'tool:1#x',
        'tool%2f..',
        'to ol:1',
        'tool:1\n',
        'tool@sha256:xyz',
      ]) {
        expect(isDockerName(name), isFalse, reason: name);
        expect(
          stateOf([
            image([name]),
          ]).images,
          isEmpty,
          reason: name,
        );
      }
    });
  });

  group('a container', () {
    DockerContainer mounting(String name) =>
        DockerContainer(name: 'x', imageId: '', mountedImages: [name]);

    test('uses the image it runs from and the images it mounts', () {
      const names = ['team/tool:1'];
      bool uses(DockerContainer container) => container.uses(digest, names);
      expect(uses(const DockerContainer(name: 'x', imageId: digest)), isTrue);
      expect(uses(const DockerContainer(name: 'x', imageId: 'y')), isFalse);
      for (final name in [
        'team/tool:1',
        'docker.io/team/tool:1',
        digest,
        '0123456789ab',
      ]) {
        expect(uses(mounting(name)), isTrue, reason: name);
      }
      for (final name in ['team/tool', 'team/tool:2', 'tool:1', '0124']) {
        expect(uses(mounting(name)), isFalse, reason: name);
      }
    });

    test('mounts "latest" when it says no tag', () {
      for (final name in ['redis', 'library/redis', 'docker.io/redis:latest']) {
        expect(
          mounting(name).uses('sha256:1', ['redis:latest']),
          isTrue,
          reason: name,
        );
      }
    });

    test('is called by its name, or by its id without one', () {
      final containers = dockerContainersOf([
        {
          'Names': ['/web-1', '/other/alias'],
          'ImageID': 'a',
        },
        {'Id': '0123456789abcdef', 'Names': <String>[]},
      ]);
      expect([for (final c in containers) c.name], ['web-1', '0123456789ab']);
      expect(dockerContainersOf(null), isEmpty);
    });
  });

  group('the words of an image', () {
    final now = DateTime(2026, 12, 24, 0, 30);

    test('say when it was built, by the calendar', () {
      for (final (created, words) in [
        (DateTime(2026, 12, 24, 0, 10), 'tạo hôm nay'),
        (DateTime(2026, 12, 25), 'tạo hôm nay'), // A clock that is ahead.
        (DateTime(2026, 12, 23, 23, 50), 'tạo hôm qua'),
        (DateTime(2026, 12, 14, 8), 'tạo 10 ngày trước'),
        (DateTime(2026, 11, 23), 'tạo 1 tháng trước'),
        (DateTime(2026, 6, 20), 'tạo 6 tháng trước'),
        (DateTime(2025, 12, 26), 'tạo 11 tháng trước'),
        (DateTime(2025, 12, 1), 'tạo hơn 1 năm trước'),
        (DateTime(2023, 1, 1), 'tạo hơn 3 năm trước'),
        (null, 'không rõ ngày tạo'),
      ]) {
        expect(VolumeStrings.imageAge(created, now), words, reason: '$created');
      }
    });

    test('do not believe a date from before Docker', () {
      final images = stateOf([
        image(['a-reproducible:1'], created: 0),
        image(['b-dated:1'], created: 1700000000),
        image(['c-from-a-zip:1'], created: 315532800),
      ]).images;
      expect(
        [for (final image in images) image.created?.year],
        [null, 2023, null],
      );
    });

    test('say what a name leaves open', () {
      DockerImage named(List<String> names) => DockerImage(
        id: 'x',
        names: names,
        ownBytes: 1,
        created: DateTime(2026, 12, 23),
      );
      for (final (names, words) in [
        (['a:1'], 'tạo hôm qua'),
        (['a:1', 'a:2', 'b:1'], 'tạo hôm qua · còn 2 tên khác'),
        (['a@$digest'], 'tạo hôm qua · không có tag'),
      ]) {
        expect(VolumeStrings.imageFacts(named(names), now), words);
      }
    });

    test('of the question name the size, the end of it, and the way back', () {
      const one = DockerImage(id: 'x', names: ['a:1'], ownBytes: 4200000000);
      final words = VolumeStrings.imageConfirmBody(one);
      expect(words, contains('4,2 GB'));
      expect(words, contains('không hoàn tác được'));
      expect(words, contains('chưa push'));
      expect(words, isNot(contains('tên của cùng một image')));
      const three = DockerImage(
        id: 'x',
        names: ['a:1', 'a:2', 'b:1'],
        ownBytes: 4200000000,
      );
      expect(VolumeStrings.imageConfirmBody(three), contains('3 tên'));
    });
  });
}
