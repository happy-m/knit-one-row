// 작품 정보: 실, 바늘, 게이지, 메모, 기간 (웹앱의 views/info.js). 적는 대로 바로 저장한다
import 'package:material_ui/material_ui.dart';

import '../model/info.dart';
import '../model/models.dart';
import '../model/storage.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/icons.dart';
import '../widgets/photos.dart';
import '../widgets/videos.dart';

const _tabs = [('yarn', '실'), ('needle', '바늘'), ('gauge', '게이지'), ('memo', '메모'), ('video', '영상'), ('date', '기간')];

/// 마지막으로 본 탭 (웹앱처럼 다시 열면 그 탭)
String _lastTab = 'yarn';

class InfoScreen extends StatefulWidget {
  const InfoScreen({super.key, required this.project});

  final Project project;

  @override
  State<InfoScreen> createState() => _InfoScreenState();
}

class _InfoScreenState extends State<InfoScreen> {
  ProjectInfo get _i => widget.project.info;
  String _tab = _lastTab;

  void _save() => Store.touch();

  void _change(VoidCallback f) {
    setState(f);
    _save();
  }

  String? _count(String k) {
    final n = switch (k) {
      'yarn' => _i.yarns.length,
      'needle' => _i.needles.length,
      'memo' => _i.memos.length,
      'video' => widget.project.videos.length,
      'gauge' => _i.hasGauge ? -1 : 0,
      _ => _i.start.isNotEmpty ? -1 : 0,
    };
    return n == 0 ? null : (n < 0 ? '✓' : '$n');
  }

  Widget _input(String value, ValueChanged<String> onChanged, {required Object key, String? hint, bool number = false, int lines = 1}) =>
      TextFormField(
        key: ValueKey(key),
        initialValue: value,
        style: inputStyle,
        minLines: lines,
        maxLines: lines == 1 ? 1 : null,
        keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : (lines > 1 ? TextInputType.multiline : null),
        decoration: inputDecoration(hint: hint),
        onChanged: (v) {
          onChanged(v.trim());
          _save();
        },
      );

  Widget _card(List<Widget> children, {String? removeLabel, VoidCallback? onRemove}) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (n, c) in children.indexed) ...[if (n > 0) const SizedBox(height: 8), c],
            if (onRemove != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: onRemove,
                  style: TextButton.styleFrom(foregroundColor: Palette.mark, textStyle: const TextStyle(fontFamily: 'Pretendard', fontSize: 13)),
                  child: Text(removeLabel!),
                ),
              ),
          ],
        ),
      );

  Widget _two(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 8), Expanded(child: b)]);

  Widget _empty(String t) => Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t, textAlign: TextAlign.center, style: hintStyle));

  List<Widget> _body() {
    switch (_tab) {
      case 'yarn':
        return [
          if (_i.yarns.isEmpty) _empty('아직 적은 실이 없습니다.'),
          for (final y in _i.yarns)
            _card(
              [
                _input(y.name, (v) => y.name = v, key: (y, 'n'), hint: '실 이름 (예: 울 100%)'),
                _two(
                  _input(y.color, (v) => y.color = v, key: (y, 'c'), hint: '색·로트'),
                  _input(y.amount, (v) => y.amount = v, key: (y, 'a'), hint: '양 (예: 3볼)'),
                ),
                _input(y.note, (v) => y.note = v, key: (y, 'o'), hint: '성분·굵기·구입처 (선택)'),
              ],
              removeLabel: '이 실 지우기',
              onRemove: () => _change(() => _i.yarns.remove(y)),
            ),
          AddButton(label: '실 추가', onTap: () => _change(() => _i.yarns.add(Yarn()))),
        ];
      case 'needle':
        return [
          if (_i.needles.isEmpty) _empty('아직 적은 바늘이 없습니다.'),
          for (final n in _i.needles)
            _card(
              [
                _two(
                  // 드롭다운 대신 아래에서 올라오는 목록 (다른 화면의 고르기와 같은 모양)
                  GestureDetector(
                    onTap: () async {
                      final v = await sheet(context, '바늘 종류', [for (final k in needleKinds) SheetItem(k, k, sub: k == n.kind ? '지금' : null)]);
                      if (v != null) _change(() => n.kind = v);
                    },
                    child: InputDecorator(
                      decoration: inputDecoration(),
                      child: Row(
                        children: [
                          Expanded(child: Text(n.kind, maxLines: 1, overflow: TextOverflow.ellipsis, style: inputStyle)),
                          const LineIcon(Ico.chev, size: 18, color: Palette.muted),
                        ],
                      ),
                    ),
                  ),
                  _input(n.mm, (v) => n.mm = v, key: (n, 'm'), hint: '굵기 mm', number: true),
                ),
                _input(n.note, (v) => n.note = v, key: (n, 'o'), hint: '용도 (예: 고무단, 몸판)'),
              ],
              removeLabel: '이 바늘 지우기',
              onRemove: () => _change(() => _i.needles.remove(n)),
            ),
          AddButton(
            label: '바늘 추가',
            onTap: () => _change(() => _i.needles.add(Needle()..kind = _i.needles.isEmpty ? '대바늘' : _i.needles.last.kind)),
          ),
        ];
      case 'gauge':
        String diff(String b, String a) {
          final x = double.tryParse(b), y = double.tryParse(a);
          if (x == null || y == null || x <= 0 || y <= 0 || x == y) return '';
          final d = y - x;
          return '${d > 0 ? '+' : ''}${d.toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '')}';
        }

        final ds = diff(_i.gauge.sts, _i.after.sts), dr = diff(_i.gauge.rows, _i.after.rows);
        Widget g(String title, Gauge x, Object tag, {String? note}) => _card([
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              _two(
                Field(label: '코', child: _input(x.sts, (v) => x.sts = v, key: (tag, 's'), number: true)),
                Field(label: '단', child: _input(x.rows, (v) => x.rows = v, key: (tag, 'r'), number: true)),
              ),
              if (note != null) Text(note, style: hintStyle),
              PhotoStrip(ids: x.photos, onChanged: () => _change(() {})),
            ]);
        return [
          const Padding(padding: EdgeInsets.only(bottom: 8), child: Text('10cm × 10cm 안의 코 수와 단 수', style: hintStyle)),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _input(_i.gaugeNote, (v) => _i.gaugeNote = v, key: 'gnote', hint: '무늬·바늘 (예: 메리야스, 4mm)'),
          ),
          g('세탁 전', _i.gauge, 'g1'),
          g('세탁 후', _i.after, 'g2', note: ds.isEmpty && dr.isEmpty ? null : '세탁 전보다 ${[if (ds.isNotEmpty) '코 $ds', if (dr.isNotEmpty) '단 $dr'].join(' · ')}'),
        ];
      case 'memo':
        return [
          AddButton(
            label: '새 메모',
            onTap: () => _change(() => _i.memos.insert(0, Memo(id: Store.uid(), at: DateTime.now().millisecondsSinceEpoch))),
          ),
          const SizedBox(height: 8),
          if (_i.memos.isEmpty) _empty('아직 메모가 없습니다.'),
          for (final m in _i.memos)
            _card(
              [
                if (m.at != null)
                  Text(() {
                    final d = DateTime.fromMillisecondsSinceEpoch(m.at!);
                    return '${d.year}.${d.month}.${d.day}';
                  }(), style: const TextStyle(fontSize: 12, color: Palette.muted)),
                _input(m.text, (v) => m.text = v, key: (m, 't'), hint: '수정한 점, 실 남은 양, 다음에 참고할 것…', lines: 3),
                PhotoStrip(ids: m.photos, onChanged: () => _change(() {})),
              ],
              removeLabel: '이 메모 지우기',
              onRemove: () async {
                if (m.text.isNotEmpty || m.photos.isNotEmpty) {
                  final ok = await confirm(context, title: '메모 지우기', body: m.photos.isEmpty ? '이 메모를 지웁니다.' : '이 메모와 첨부한 사진을 지웁니다.', ok: '지우기', danger: true);
                  if (!ok) return;
                }
                for (final id in m.photos) {
                  Storage.deleteFile(id);
                }
                _change(() => _i.memos.remove(m));
              },
            ),
        ];
      case 'video':
        final vs = widget.project.videos;
        return [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text("뜨기 화면의 '영상' 버튼과 같은 목록입니다. 누르면 유튜브(또는 그 링크)로 열립니다.", style: hintStyle),
          ),
          if (vs.isEmpty) _empty(widget.project.videosScanned ? '도안에서 찾은 영상이 없습니다.' : '아직 영상이 없습니다.'),
          for (final (i, x) in vs.indexed)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Palette.line)),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => openExternal(context, x.url),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(x.name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
                            Text(x.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: Palette.muted)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconBtn(
                    paths: Ico.more,
                    label: '이름 바꾸기·빼기',
                    onTap: () async {
                      if (await editVideo(context, widget.project, i)) setState(() {});
                    },
                  ),
                ],
              ),
            ),
          AddButton(
            label: '링크 직접 추가',
            onTap: () async {
              if (await addVideoLink(context, widget.project)) setState(() {});
            },
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: OutlinedButton(
              onPressed: () async {
                await runVideoScan(context, widget.project);
                if (mounted) setState(() {});
              },
              child: Text(widget.project.videosScanned ? '도안에서 다시 찾기' : '도안의 QR 코드·링크에서 찾기'),
            ),
          ),
        ];
      default:
        Widget date(String label, String value, ValueChanged<String> set) => Field(
              label: label,
              child: GestureDetector(
                onTap: () async {
                  final now = DateTime.now();
                  final cur = DateTime.tryParse(value);
                  final d = await showDatePicker(
                    context: context,
                    initialDate: cur ?? now,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(now.year + 5),
                  );
                  if (d == null) return;
                  String two(int n) => n.toString().padLeft(2, '0');
                  _change(() => set('${d.year}-${two(d.month)}-${two(d.day)}'));
                },
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.only(left: 14),
                  decoration: BoxDecoration(color: Palette.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Palette.line)),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(value.isEmpty ? '고르기' : fmtDate(value), style: inputStyle.copyWith(color: value.isEmpty ? Palette.muted : Palette.ink)),
                      ),
                      if (value.isNotEmpty)
                        IconButton(
                          onPressed: () => _change(() => set('')),
                          icon: const Text('✕', style: TextStyle(fontSize: 14, color: Palette.muted)),
                          tooltip: '지우기',
                        ),
                    ],
                  ),
                ),
              ),
            );
        return [
          _two(date('시작한 날', _i.start, (v) => _i.start = v), date('완성한 날', _i.end, (v) => _i.end = v)),
          const Text("완성한 날을 비워 두면 '진행 중'으로 보입니다.", style: hintStyle),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: Header(title: '작품 정보', sub: widget.project.name),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            // 탭 (웹앱의 .tabs)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Palette.line))),
              child: Row(
                children: [
                  for (final (k, label) in _tabs)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _tab = _lastTab = k),
                        child: Container(
                          height: 46,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: _tab == k ? Palette.mocha : Colors.transparent, width: 2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _tab == k ? Palette.ink : Palette.muted)),
                              if (_count(k) != null) ...[
                                const SizedBox(width: 4),
                                Container(
                                  constraints: const BoxConstraints(minWidth: 18),
                                  height: 18,
                                  padding: const EdgeInsets.symmetric(horizontal: 5),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(color: const Color(0xFFEFE8E2), borderRadius: BorderRadius.circular(9)),
                                  child: Text(_count(k)!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Palette.mocha)),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  ..._body(),
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('적는 대로 바로 저장됩니다.', textAlign: TextAlign.center, style: hintStyle),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
