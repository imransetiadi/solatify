import 'dart:io';
import 'dart:typed_data';

/// A phone whose storage can be filled: from then on nothing can be written to
/// a file, but files can be read, renamed and deleted.
///
///     IOOverrides.global = phone;
final class FullPhone extends IOOverrides {
  bool isFull = false;

  /// The path of a file that is broken, until it is renamed.
  String? broken;

  @override
  File createFile(String path) => _File(super.createFile(path), this);

  void write(String path) {
    if (!isFull) return;
    throw FileSystemException(
      'writeFrom failed',
      path,
      const OSError('No space left on device', 28),
    );
  }
}

/// Only what Hive and the app use.
class _File implements File {
  _File(this._file, this._phone);

  final File _file;
  final FullPhone _phone;

  @override
  String get path => _file.path;

  @override
  Future<bool> exists() => _file.exists();

  @override
  bool existsSync() => _file.existsSync();

  @override
  Future<int> length() => _file.length();

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Uint8List readAsBytesSync() => _file.readAsBytesSync();

  @override
  Future<File> create({bool recursive = false, bool exclusive = false}) async {
    if (!await exists()) _phone.write(path);
    await _file.create(recursive: recursive, exclusive: exclusive);
    return this;
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    if (!await exists()) _phone.write(path);
    if (path == _phone.broken) {
      throw FileSystemException('open failed', path, const OSError('I/O', 5));
    }
    return _OpenFile(await _file.open(mode: mode), _phone);
  }

  @override
  Future<File> writeAsBytes(
    List<int> bytes, {
    FileMode mode = FileMode.write,
    bool flush = false,
  }) async {
    _phone.write(path);
    await _file.writeAsBytes(bytes, mode: mode, flush: flush);
    return this;
  }

  @override
  Future<File> rename(String newPath) async {
    if (path == _phone.broken) _phone.broken = null;
    return _File(await _file.rename(newPath), _phone);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) =>
      _file.delete(recursive: recursive);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _OpenFile implements RandomAccessFile {
  _OpenFile(this._file, this._phone);

  final RandomAccessFile _file;
  final FullPhone _phone;

  @override
  String get path => _file.path;

  @override
  Future<int> length() => _file.length();

  @override
  Future<int> readInto(List<int> buffer, [int start = 0, int? end]) =>
      _file.readInto(buffer, start, end);

  @override
  Future<Uint8List> read(int count) => _file.read(count);

  @override
  Future<RandomAccessFile> writeFrom(
    List<int> buffer, [
    int start = 0,
    int? end,
  ]) async {
    _phone.write(path);
    await _file.writeFrom(buffer, start, end);
    return this;
  }

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await _file.setPosition(position);
    return this;
  }

  @override
  Future<RandomAccessFile> truncate(int length) async {
    await _file.truncate(length);
    return this;
  }

  @override
  Future<RandomAccessFile> flush() async {
    await _file.flush();
    return this;
  }

  @override
  Future<RandomAccessFile> lock([
    FileLock mode = FileLock.exclusive,
    int start = 0,
    int end = -1,
  ]) async {
    await _file.lock(mode, start, end);
    return this;
  }

  @override
  Future<void> close() => _file.close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
