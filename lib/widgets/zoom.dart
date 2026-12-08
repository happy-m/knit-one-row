// 확대·축소 버튼과 확대 보기 (웹앱의 .cv-zoom: 오른쪽 아래, − 위에 + 아래)
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// 창 가운데를 기준으로 확대·축소한다 (가운데 점이 그대로 가운데에 남게)
void zoomBy(TransformationController view, Size box, double factor, {double max = 14}) {
  if (box.isEmpty) return;
  final m = view.value;
  final s0 = m.getMaxScaleOnAxis();
  final s1 = (s0 * factor).clamp(1.0, max);
  final c = Offset(box.width / 2, box.height / 2);
  var tx = c.dx - (c.dx - m.storage[12]) * s1 / s0;
  var ty = c.dy - (c.dy - m.storage[13]) * s1 / s0;
  tx = tx.clamp(box.width - box.width * s1, 0.0);
  ty = ty.clamp(box.height - box.height * s1, 0.0);
  view.value = Matrix4.diagonal3Values(s1, s1, 1)..setTranslationRaw(tx, ty, 0);
}

class ZoomButtons extends StatelessWidget {
  const ZoomButtons({super.key, required this.onZoom});

  /// 1보다 크면 확대, 작으면 축소
  final ValueChanged<double> onZoom;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ZoomBtn(text: '−', label: '축소', onTap: () => onZoom(1 / 1.6)),
        const SizedBox(height: 6),
        _ZoomBtn(text: '+', label: '확대', onTap: () => onZoom(1.6)),
      ],
    );
  }
}

class _ZoomBtn extends StatelessWidget {
  const _ZoomBtn({required this.text, required this.label, required this.onTap});

  final String text;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xEBFFFFFF),
            border: Border.all(color: Palette.line),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(text, style: const TextStyle(fontSize: 22, height: 1, fontWeight: FontWeight.w400, color: Palette.ink)),
        ),
      ),
    );
  }
}

/// 흰 상자 안에서 그림을 두 손가락·버튼으로 확대해 보는 칸 (웹앱의 .pv-full / .k-chart)
class ZoomBox extends StatefulWidget {
  const ZoomBox({super.key, required this.aspect, required this.child, this.controller, this.maxScale = 14, this.margin = const EdgeInsets.symmetric(horizontal: 12), this.overlay = const []});

  /// 그림의 가로/세로 비율
  final double aspect;
  final Widget child;
  final TransformationController? controller;
  final double maxScale;
  final EdgeInsets margin;

  /// 상자 위에 겹칠 것 (왼쪽 아래 단추 등)
  final List<Widget> overlay;

  @override
  State<ZoomBox> createState() => ZoomBoxState();
}

class ZoomBoxState extends State<ZoomBox> {
  late final TransformationController _own = TransformationController();
  TransformationController get view => widget.controller ?? _own;
  Size box = Size.zero;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: widget.margin,
      decoration: BoxDecoration(
        color: Palette.white,
        border: Border.all(color: Palette.line),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, c) {
                box = c.biggest;
                return InteractiveViewer(
                  transformationController: view,
                  minScale: 1,
                  maxScale: widget.maxScale,
                  child: Center(child: AspectRatio(aspectRatio: widget.aspect, child: widget.child)),
                );
              },
            ),
          ),
          ...widget.overlay,
          Positioned(right: 8, bottom: 8, child: ZoomButtons(onZoom: (f) => zoomBy(view, box, f, max: widget.maxScale))),
        ],
      ),
    );
  }
}
