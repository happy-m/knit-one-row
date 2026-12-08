// 백업 파일: 작품·파트·진행 기록과 도안 PDF, 사진을 파일 하나로 묶는다 (웹앱 model/backup.js와 같은 모양).
// 형식: "KNITBAK1"(8바이트) + JSON 길이(uint32 LE) + JSON(UTF-8) + 파일 데이터들을 이어 붙임.
// 웹앱 백업과 구별하려고 JSON의 app 값을 'knit-one-row'로 둔다
import 'dart:convert';
import 'dart:typed_data';

import '../models/models.dart';
import 'store.dart';

const _magic = 'KNITBAK1';
const _app = 'knit-one-row';

class BackupError implements Exception {
  BackupError(this.message);
  final String message;
}

/// 백업 파일 바이트를 만든다 (저장소와 무관한 순수 변환, 테스트용으로 따로 둔다)
Uint8List encodeBackup({required int created, required List<Map<String, Object?>> projects, required List<(String, Uint8List)> files}) {
  final meta = {
    'app': _app,
    'v': 1,
    'created': created,
    'projects': projects,
    'files': [for (final (id, b) in files) {'id': id, 'size': b.length}],
  };
  final json = utf8.encode(jsonEncode(meta));
  final out = BytesBuilder(copy: false)
    ..add(ascii.encode(_magic))
    ..add((ByteData(4)..setUint32(0, json.length, Endian.little)).buffer.asUint8List())
    ..add(json);
  for (final (_, b) in files) {
    out.add(b);
  }
  return out.takeBytes();
}

/// 지금 작품들로 백업 파일 내용과 이름을 만든다
Future<({Uint8List bytes, String name, int count})> buildBackup() async {
  await Store.saveNow();
  final files = <(String, Uint8List)>[];
  Future<void> add(String id) async {
    if (files.any((f) => f.$1 == id)) return;
    final b = await Store.file(id);
    if (b != null) files.add((id, b));
  }

  for (final p in Store.projects) {
    await add(p.id); // 도안 PDF
    for (final ph in p.info.photoIds) {
      await add(ph);
    }
  }
  final bytes = encodeBackup(
    created: DateTime.now().millisecondsSinceEpoch,
    projects: [for (final p in Store.projects) p.toJson()],
    files: files,
  );
  final d = DateTime.now();
  String two(int n) => n.toString().padLeft(2, '0');
  return (bytes: bytes, name: '뜨개한단-백업-${d.year}${two(d.month)}${two(d.day)}.knitbak', count: Store.projects.length);
}

class Backup {
  Backup(this.created, this.projects, this.files);
  final int created;
  final List<Map<String, Object?>> projects;
  final Map<String, Uint8List> files;
}

Backup readBackup(Uint8List buf) {
  if (buf.length < 12 || ascii.decode(buf.sublist(0, 8), allowInvalid: true) != _magic) throw BackupError('백업 파일이 아니거나 손상된 파일입니다.');
  final len = ByteData.sublistView(buf, 8, 12).getUint32(0, Endian.little);
  if (12 + len > buf.length) throw BackupError('백업 파일이 손상됐습니다.');
  final meta = jsonDecode(utf8.decode(buf.sublist(12, 12 + len))) as Map;
  if (meta['app'] == 'knit') throw BackupError('기존 웹앱(뜨개한단)에서 만든 백업은 아직 가져올 수 없습니다.');
  if (meta['app'] != _app || meta['projects'] is! List) throw BackupError('백업 파일이 아니거나 손상된 파일입니다.');
  var off = 12 + len;
  final files = <String, Uint8List>{};
  for (final f in (meta['files'] as List? ?? const [])) {
    final size = ((f as Map)['size'] as num).toInt();
    if (off + size > buf.length) throw BackupError('백업 파일이 손상됐습니다.');
    files['${f['id']}'] = Uint8List.sublistView(buf, off, off + size);
    off += size;
  }
  return Backup(
    (meta['created'] as num?)?.toInt() ?? 0,
    [for (final p in meta['projects'] as List) (p as Map).cast<String, Object?>()],
    files,
  );
}

/// 같은 작품은 백업 내용으로 바꾸고, 나머지 작품은 그대로 둔다. 가져온 작품 수
Future<int> restoreBackup(Backup b) async {
  final ps = [for (final j in b.projects) Project.fromJson(j)];
  await Store.putProjects(ps, b.files);
  return ps.length;
}
