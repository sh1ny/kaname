import 'dart:io';

// Probe the original path from a separate process. POSIX locks held by another
// descriptor in this process would not tell us whether the lock is live.
Future<void> main(List<String> arguments) async {
  final file = await File(arguments.single).open(mode: FileMode.append);
  try {
    await file.lock(FileLock.exclusive);
    stdout.writeln('free');
  } on FileSystemException catch (error) {
    if (!const {11, 13, 35, 33}.contains(error.osError?.errorCode)) rethrow;
    stdout.writeln('held');
  } finally {
    await file.close();
  }
}
