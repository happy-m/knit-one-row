// 왼쪽으로 밀면 오른쪽에 '삭제' 버튼이 드러나는 줄·카드. 버튼을 눌러야 지워진다 (밀기만 해서는 안 지워진다)
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

class SwipeDelete extends StatefulWidget {
  const SwipeDelete({super.key, required this.child, required this.onDelete, this.radius = 0});

  final Widget child;
  final VoidCallback onDelete;

  /// 삭제 버튼의 모서리 (카드 위에 쓸 때 카드와 맞춘다)
  final double radius;

  @override
  State<SwipeDelete> createState() => _SwipeDeleteState();
}

class _SwipeDeleteState extends State<SwipeDelete> {
  /// 버튼이 다 드러났을 때 내용의 오른쪽이 줄어든 너비
  static const _open = 80.0;

  /// 지금 밀려난 거리 (0 ~ _open)
  double _dx = 0;
  bool _dragging = false;

  void _settle(double to) => setState(() {
        _dx = to;
        _dragging = false;
      });

  @override
  Widget build(BuildContext context) {
    final shown = _dx > 0;
    return Stack(
      children: [
        if (shown)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: _open - 8,
            child: GestureDetector(
              onTap: () {
                _settle(0);
                widget.onDelete();
              },
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Palette.mark, borderRadius: BorderRadius.circular(widget.radius)),
                child: const Text('삭제', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.white)),
              ),
            ),
          ),
        // 내용을 화면 밖으로 밀어내지 않고 오른쪽을 좁혀서 자리를 낸다 (왼쪽에 있는 글이 계속 보이게)
        AnimatedPadding(
          duration: _dragging ? Duration.zero : const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(right: _dx),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // 열려 있을 때 내용을 누르면 닫기만 한다
            onTap: shown ? () => _settle(0) : null,
            onHorizontalDragUpdate: (d) => setState(() {
              _dragging = true;
              _dx = (_dx - d.delta.dx).clamp(0, _open);
            }),
            onHorizontalDragEnd: (_) => _settle(_dx > _open / 2 ? _open : 0),
            onHorizontalDragCancel: () => _settle(0),
            child: AbsorbPointer(absorbing: shown, child: widget.child),
          ),
        ),
      ],
    );
  }
}
