// 작품과 파트. 지금은 메모리에만 둔다 (저장은 다음 단계에서 붙인다)
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show ValueNotifier;

import 'package:pdfrx/pdfrx.dart';

enum PartKind { chart, circ, text }

class Part {
  Part({required this.id, required this.name, required this.kind, required this.page});

  final String id;
  String name;
  PartKind kind;

  /// 차트가 있는 쪽 (1부터)
  int page;

  /// 사용자가 잡은 차트 영역 (쪽 기준 0~1)
  Rect? area;

  /// 격자 선 위치 (쪽 기준 0~1). 세로 선 xs, 가로 선 ys(위에서 아래로)
  List<double>? xs;
  List<double>? ys;

  /// 맨 아래 단 번호, 코 번호가 시작하는 값과 방향
  int rowStart = 1;
  int colStart = 1;
  bool rtl = true;

  /// 뜨는 방식: 원통인지, 평면이면 첫 단이 겉면인지. null이면 아직 안 정함
  bool? round;
  bool firstRightSide = true;

  /// 진행
  int row = 1;
  bool done = false;
  bool touched = false;

  bool get hasGrid => xs != null && ys != null && xs!.length > 2 && ys!.length > 2;
  bool get ready => hasGrid && round != null;
  int get rows => hasGrid ? ys!.length - 1 : 0;
  int get cols => hasGrid ? xs!.length - 1 : 0;
  int get firstRow => rowStart;
  int get lastRow => rowStart + rows - 1;

  /// 그 단이 겉면인지 (원통은 늘 겉면)
  bool isRightSide(int r) {
    if (round ?? false) return true;
    final even = (r - firstRow) % 2 == 0;
    return even ? firstRightSide : !firstRightSide;
  }

  /// 단 번호 → 위에서부터 센 줄 번호
  int rowIndexOf(int r) => rows - 1 - (r - rowStart);
}

class Project {
  Project({
    required this.id,
    required this.name,
    required this.size,
    required this.fileName,
    required this.bytes,
    required this.doc,
  });

  final String id;
  String name;
  String size;
  final String fileName;
  final Uint8List bytes;
  final PdfDocument doc;
  final List<Part> parts = [];
  String? lastPartId;

  int get pages => doc.pages.length;
}

class Store {
  static final List<Project> projects = [];
  static int _seq = 0;

  /// 작품·파트·진행이 바뀔 때마다 올린다 (목록 화면이 듣고 다시 그린다)
  static final ValueNotifier<int> changed = ValueNotifier<int>(0);
  static void touch() => changed.value++;
  static String uid() => '${DateTime.now().microsecondsSinceEpoch}-${_seq++}';
}
