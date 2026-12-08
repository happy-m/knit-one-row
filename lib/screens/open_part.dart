// 파트를 열 때 갈 화면: 다 맞췄으면 뜨기, 격자만 맞췄으면 뜨는 방식, 아니면 아직 안 맞춘 구간의 격자 맞추기
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import 'area_screen.dart';
import 'knit_screen.dart';
import 'mode_screen.dart';

Widget partScreen(Project project, Part part) {
  if (part.ready) return KnitScreen(project: project, part: part);
  if (part.hasGrid) return ModeScreen(project: project, part: part);
  final i = part.segs.indexWhere((s) => !s.hasGrid);
  return AreaScreen(project: project, part: part, seg: i < 0 ? 0 : i);
}
