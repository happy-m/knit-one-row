// 아이콘: 웹앱(js/ui.js)과 같은 선 그림. 24×24 칸에 둥근 끝 선으로 그린다
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

class Ico {
  static const back = '<path d="M15 5l-7 7 7 7"/>';
  static const plus = '<path d="M12 5v14M5 12h14"/>';
  static const undo = '<path d="M9 14L4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 010 11H11"/>';
  static const left = '<path d="M20 12H4M10 6l-6 6 6 6"/>';
  static const right = '<path d="M4 12h16M14 6l6 6-6 6"/>';
  static const check = '<path d="M5 12.5l4.5 4.5L19 7.5"/>';
  static const chev = '<path d="M6 9l6 6 6-6"/>';
  static const edit = '<path d="M4 20h4L19 9l-4-4L4 16v4z"/>';
  static const file = '<path d="M14 3H7a2 2 0 00-2 2v14a2 2 0 002 2h10a2 2 0 002-2V8z"/><path d="M14 3v5h5"/>';
  static const close = '<path d="M6 6l12 12M18 6L6 18"/>';
  static const memo = '<path d="M12 3H5a2 2 0 00-2 2v14a2 2 0 002 2h14a2 2 0 002-2v-7"/><path d="M18.4 2.6a2.1 2.1 0 013 3L12 15l-4 1 1-4z"/>';
  static const swap = '<path d="M4 8h15M15 4l4 4-4 4"/><path d="M20 16H5M9 12l-4 4 4 4"/>';
  static const updown = '<path d="M8 20V4M4 8l4-4 4 4"/><path d="M16 4v16M12 16l4 4 4-4"/>';
  static const repeat = '<path d="M17 2l4 4-4 4"/><path d="M3 11V9a3 3 0 013-3h15"/><path d="M7 22l-4-4 4-4"/><path d="M21 13v2a3 3 0 01-3 3H3"/>';
  static const more = '<circle cx="5" cy="12" r="1.4"/><circle cx="12" cy="12" r="1.4"/><circle cx="19" cy="12" r="1.4"/>';
}

/// 선 아이콘 하나. size: 그려지는 크기, stroke: 24칸 기준 선 굵기
class LineIcon extends StatelessWidget {
  const LineIcon(this.paths, {super.key, this.size = 20, this.stroke = 2, this.color});

  final String paths;
  final double size;
  final double stroke;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? const Color(0xFF2F3B33);
    final hex = '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="$hex" '
        'stroke-opacity="${c.a.toStringAsFixed(3)}" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">$paths</svg>';
    return SvgPicture.string(svg, width: size, height: size);
  }
}

/// 이어서 뜨기 버튼의 삼각형 (웹앱의 .play)
class PlayIcon extends StatelessWidget {
  const PlayIcon({super.key, this.color = const Color(0xFFFFFFFF)});

  final Color color;

  @override
  Widget build(BuildContext context) {
    final hex = '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16"><path d="M4.5 2.5l9 5.5-9 5.5z" fill="$hex"/></svg>',
      width: 16,
      height: 16,
    );
  }
}
