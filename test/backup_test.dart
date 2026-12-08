// 백업 파일 형식 (data/backup.dart): 만든 것을 그대로 읽는지, 잘못된 파일을 알아보는지
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:knit_one_row/data/backup.dart';

void main() {
  final pdf = Uint8List.fromList(List.generate(300, (i) => i % 256));
  final photo = Uint8List.fromList([1, 2, 3]);

  test('만든 백업을 다시 읽으면 작품과 파일이 그대로', () {
    final bytes = encodeBackup(
      created: 1234,
      projects: [
        {'id': 'p1', 'name': '큐브벨', 'pages': 2},
      ],
      files: [('p1', pdf), ('ph-1', photo)],
    );
    final b = readBackup(bytes);
    expect(b.created, 1234);
    expect(b.projects.single['name'], '큐브벨');
    expect(b.files.keys, ['p1', 'ph-1']);
    expect(b.files['p1'], pdf);
    expect(b.files['ph-1'], photo);
  });

  test('백업 파일이 아니면 안내', () {
    expect(() => readBackup(Uint8List.fromList(utf8.encode('hello world, not a backup'))), throwsA(isA<BackupError>()));
  });

  test('잘린 파일이면 안내', () {
    final bytes = encodeBackup(created: 1, projects: const [], files: [('p1', pdf)]);
    expect(() => readBackup(Uint8List.sublistView(bytes, 0, bytes.length - 10)), throwsA(isA<BackupError>()));
  });

  test('기존 웹앱 백업은 아직 못 가져온다고 안내', () {
    final json = utf8.encode(jsonEncode({'app': 'knit', 'projects': []}));
    final head = ByteData(4)..setUint32(0, json.length, Endian.little);
    final bytes = Uint8List.fromList([...ascii.encode('KNITBAK1'), ...head.buffer.asUint8List(), ...json]);
    expect(
      () => readBackup(bytes),
      throwsA(isA<BackupError>().having((e) => e.message, 'message', contains('웹앱'))),
    );
  });
}
