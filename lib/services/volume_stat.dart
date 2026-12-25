/// `lstat` for the Volume feature, through dart:ffi.
///
/// Dart's own FileStat follows symbolic links and knows neither the device,
/// the owner, the inode nor the allocated blocks — exactly what the safety
/// checks and the measuring need. This asks the C library directly. macOS
/// only, like the app.
library;

import 'dart:ffi';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';

/// `struct stat` of macOS with the 64-bit inode layout, which is the only
/// one on Apple Silicon; validated against `stat -f` by a test.
final class _DarwinStat extends Struct {
  @Int32()
  external int dev;
  @Uint16()
  external int mode;
  @Uint16()
  external int nlink;
  @Uint64()
  external int ino;
  @Uint32()
  external int uid;
  @Uint32()
  external int gid;
  @Int32()
  external int rdev;
  @Int64()
  external int atimeSec;
  @Int64()
  external int atimeNsec;
  @Int64()
  external int mtimeSec;
  @Int64()
  external int mtimeNsec;
  @Int64()
  external int ctimeSec;
  @Int64()
  external int ctimeNsec;
  @Int64()
  external int birthSec;
  @Int64()
  external int birthNsec;
  @Int64()
  external int size;
  @Int64()
  external int blocks;
  @Int32()
  external int blksize;
  @Uint32()
  external int flags;
  @Uint32()
  external int gen;
  @Int32()
  external int lspare;
  @Array(2)
  external Array<Int64> qspare;
}

typedef _StatC = Int32 Function(Pointer<Utf8>, Pointer<_DarwinStat>);
typedef _StatDart = int Function(Pointer<Utf8>, Pointer<_DarwinStat>);

final DynamicLibrary _libc = DynamicLibrary.process();

/// On Intel the 64-bit inode variants carry a suffix; on Apple Silicon they
/// are the only variants and have the plain name.
String _inode64(String name) =>
    Abi.current() == Abi.macosX64 ? '$name\$INODE64' : name;

final _StatDart _lstat = _libc.lookupFunction<_StatC, _StatDart>(
  _inode64('lstat'),
);

final _StatDart _stat = _libc.lookupFunction<_StatC, _StatDart>(
  _inode64('stat'),
);

final int Function() _geteuid = _libc
    .lookupFunction<Uint32 Function(), int Function()>('geteuid');

final int Function(Pointer<Utf8>, int) _lchmod = _libc
    .lookupFunction<
      Int32 Function(Pointer<Utf8>, Uint16),
      int Function(Pointer<Utf8>, int)
    >('lchmod');

final int Function(int, Pointer<Utf8>, int) _procPidPath = _libc
    .lookupFunction<
      Int32 Function(Int32, Pointer<Utf8>, Uint32),
      int Function(int, Pointer<Utf8>, int)
    >('proc_pidpath');

final int Function(int, int, int, Pointer<Uint8>, int) _procPidInfo = _libc
    .lookupFunction<
      Int32 Function(Int32, Int32, Uint64, Pointer<Uint8>, Int32),
      int Function(int, int, int, Pointer<Uint8>, int)
    >('proc_pidinfo');

final int Function(Pointer<Uint32>) _machTimebaseInfo = _libc
    .lookupFunction<
      Int32 Function(Pointer<Uint32>),
      int Function(Pointer<Uint32>)
    >('mach_timebase_info');

final int Function(
  Pointer<Utf8>,
  Pointer<Uint8>,
  Pointer<Size>,
  Pointer<Void>,
  int,
)
_sysctlByName = _libc
    .lookupFunction<
      Int32 Function(
        Pointer<Utf8>,
        Pointer<Uint8>,
        Pointer<Size>,
        Pointer<Void>,
        Size,
      ),
      int Function(
        Pointer<Utf8>,
        Pointer<Uint8>,
        Pointer<Size>,
        Pointer<Void>,
        int,
      )
    >('sysctlbyname');

final int Function(int, int) _setThreadQos = _libc
    .lookupFunction<Int32 Function(Uint32, Int32), int Function(int, int)>(
      'pthread_set_qos_class_self_np',
    );

/// What one lstat call says about a path, without ever following a link.
class StatFacts {
  const StatFacts({
    required this.device,
    required this.inode,
    required this.mode,
    required this.hardLinks,
    required this.ownerUid,
    required this.size,
    required this.allocatedBytes,
    required this.changedAt,
  });

  final int device;
  final int inode;
  final int mode;
  final int hardLinks;
  final int ownerUid;
  final int size;

  /// st_blocks are 512-byte units, whatever the block size of the volume:
  /// what the file really takes up, which for sparse or cloned files is less
  /// than [size].
  final int allocatedBytes;

  /// When it last changed, in seconds since 1970: the later of the time its
  /// content was written and the time its name, mode or links were.
  final int changedAt;

  static const int _formatMask = 0xF000; // S_IFMT
  static const int _directory = 0x4000; // S_IFDIR
  static const int _regular = 0x8000; // S_IFREG
  static const int _link = 0xA000; // S_IFLNK

  bool get isDirectory => mode & _formatMask == _directory;
  bool get isRegularFile => mode & _formatMask == _regular;
  bool get isLink => mode & _formatMask == _link;

  /// Whether the owner may read, write and enter, which emptying a directory
  /// needs. The Go module cache keeps its folders read-only.
  bool get ownerHasAccess => mode & _ownerAccess == _ownerAccess;

  /// Whether [other] is the very same file, not just one at the same path.
  bool isSameFileAs(StatFacts other) =>
      device == other.device && inode == other.inode;

  /// What tells this file from every other one, in the form in which the
  /// table of open files has it (`FileIdentity` of volume_model.dart): the
  /// device as the unsigned number lsof prints, and the inode.
  (int, int) get identity => (device & 0xFFFFFFFF, inode);
}

const int _ownerAccess = 0x1C0; // u+rwx

/// The facts of [path] itself — a link is reported as a link, never its
/// target. Null when there is nothing there (or it is unreadable).
StatFacts? lstatPath(String path) => _factsOf(_lstat, path);

/// The facts of what [path] leads to, through every link on the way. Only for
/// knowing which file a link names: nothing is ever measured or deleted
/// through one. Null when it leads nowhere or cannot be read.
StatFacts? statFollowing(String path) => _factsOf(_stat, path);

StatFacts? _factsOf(_StatDart stat, String path) {
  final native = path.toNativeUtf8();
  final buffer = calloc<_DarwinStat>();
  try {
    if (stat(native, buffer) != 0) return null;
    final raw = buffer.ref;
    return StatFacts(
      device: raw.dev,
      inode: raw.ino,
      mode: raw.mode,
      hardLinks: raw.nlink,
      ownerUid: raw.uid,
      size: raw.size,
      allocatedBytes: raw.blocks * 512,
      changedAt: raw.mtimeSec > raw.ctimeSec ? raw.mtimeSec : raw.ctimeSec,
    );
  } finally {
    calloc.free(buffer);
    malloc.free(native);
  }
}

/// The user this process runs as; folders of anybody else are never touched.
int currentUid() => _geteuid();

/// Gives the owner access to the folder [path], for clearing inside
/// read-only folders like the Go module cache. Never follows a link.
bool addOwnerAccess(String path, int mode) {
  final native = path.toNativeUtf8();
  try {
    return _lchmod(native, (mode & 0xFFF) | _ownerAccess) == 0;
  } finally {
    malloc.free(native);
  }
}

/// The executable a process runs, as the kernel knows it; null when it does
/// not say. `ps -o comm=` is no substitute: it repeats whatever the program
/// was told to call itself.
String? executableOf(int pid) {
  const size = 4096; // PROC_PIDPATHINFO_MAXSIZE
  final buffer = calloc<Uint8>(size).cast<Utf8>();
  try {
    final length = _procPidPath(pid, buffer, size);
    return length <= 0 ? null : buffer.toDartString(length: length);
  } catch (_) {
    return null; // Not UTF-8.
  } finally {
    calloc.free(buffer);
  }
}

/// What the kernel knows about a running process. Pids are used again, but
/// never together with the same [start].
class ProcessFacts {
  const ProcessFacts({
    required this.uid,
    required this.start,
    required this.cpu,
  });

  final int uid;

  /// When it started, in microseconds since 1970.
  final int start;

  /// The time all its threads have run so far.
  final Duration cpu;
}

/// The facts of the process [pid]; null when it is gone, or belongs to
/// somebody else, whose processes the kernel keeps to itself.
ProcessFacts? processFactsOf(int pid) {
  const allInfo = 2; // PROC_PIDTASKALLINFO
  const size = 232; // struct proc_bsdinfo, then struct proc_taskinfo
  final buffer = calloc<Uint8>(size);
  final timebase = calloc<Uint32>(2);
  try {
    if (_procPidInfo(pid, allInfo, 0, buffer, size) != size) return null;
    if (_machTimebaseInfo(timebase) != 0) return null;
    final bytes = ByteData.sublistView(buffer.asTypedList(size));
    int word(int offset) => bytes.getUint64(offset, Endian.host);
    final ticks = word(152) + word(160); // pti_total_user, pti_total_system
    return ProcessFacts(
      uid: bytes.getUint32(20, Endian.host), // pbi_uid
      // pbi_start_tvsec, pbi_start_tvusec
      start: word(120) * Duration.microsecondsPerSecond + word(128),
      cpu: Duration(microseconds: ticks * timebase[0] ~/ timebase[1] ~/ 1000),
    );
  } finally {
    calloc.free(timebase);
    calloc.free(buffer);
  }
}

/// The version of macOS as the kernel says it, like "15.3.1"; null when it
/// does not say. What Dart knows about the system is no substitute: that is
/// a sentence in the language of the Mac, and a program built for an older
/// macOS may be told an older number there.
String? macOSVersion() {
  const length = 64;
  final name = 'kern.osproductversion'.toNativeUtf8();
  final buffer = calloc<Uint8>(length);
  final size = calloc<Size>()..value = length - 1;
  try {
    if (_sysctlByName(name, buffer, size, nullptr, 0) != 0) return null;
    return buffer.cast<Utf8>().toDartString();
  } catch (_) {
    return null; // No such call, or not UTF-8.
  } finally {
    calloc.free(size);
    calloc.free(buffer);
    malloc.free(name);
  }
}

/// Runs [work] with the low priority of housekeeping. [work] has to be
/// synchronous: only then does it stay on the thread this is set for.
T atLowPriority<T>(T Function() work) {
  const utility = 0x11, normal = 0x15; // QOS_CLASS_UTILITY, QOS_CLASS_DEFAULT
  _setThreadQos(utility, 0);
  try {
    return work();
  } finally {
    _setThreadQos(normal, 0);
  }
}
