import 'dart:convert';
import 'dart:io';

import 'package:bookmarkhub_android/domain/backup/backup_models.dart';

class PathFileReader implements FileReader {
  PathFileReader(this.path);

  final String path;

  @override
  Future<String> read() => File(path).readAsString(encoding: utf8);
}
