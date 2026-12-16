// 파트를 열 때 갈 화면: 글 설명이면 설명 영역 잡기·뜨기. 기호 차트는 다 맞췄으면 뜨기, 격자만 맞췄으면 뜨는 방식, 아니면 아직 안 맞춘 구간의 격자 맞추기
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import 'area_screen.dart';
import 'knit_screen.dart';
import 'mode_screen.dart';
import 'motif/motif_setup_screen.dart';
import 'motif_knit_screen.dart';
import 'text/text_area_screen.dart';
import 'text_knit_screen.dart';

/// 파트를 처음부터 다시 맞출 때 갈 화면 (도안 형태마다 다르다)
Widget setupScreen(Project project, Part part) => part.isCirc
    ? MotifSetupScreen(project: project, part: part)
    : part.isText
        ? TextAreaScreen(project: project, part: part)
        : AreaScreen(project: project, part: part);

Widget partScreen(Project project, Part part) {
  if (part.isCirc) {
    return part.ready ? MotifKnitScreen(project: project, part: part) : MotifSetupScreen(project: project, part: part);
  }
  if (part.isText) {
    if (part.ready) return TextKnitScreen(project: project, part: part);
    final i = part.segs.indexWhere((s) => s.area == null);
    return TextAreaScreen(project: project, part: part, seg: i < 0 ? 0 : i);
  }
  if (part.ready) return KnitScreen(project: project, part: part);
  if (part.hasGrid) return ModeScreen(project: project, part: part);
  final i = part.segs.indexWhere((s) => !s.hasGrid);
  return AreaScreen(project: project, part: part, seg: i < 0 ? 0 : i);
}
