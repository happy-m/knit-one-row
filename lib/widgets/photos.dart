// 작품 정보에 붙이는 사진: 작은 사진 줄, 사진 추가, 크게 보기 (웹앱 views/info.js의 사진)
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../model/models.dart';
import '../model/storage.dart';
import '../platform/files.dart';
import '../theme.dart';
import 'common.dart';
import 'dialogs.dart';
import 'icons.dart';

/// 한 번 읽은 사진은 기억해 둔다 (탭을 오갈 때 다시 읽지 않게)
final Map<String, Future<Uint8List?>> _cache = {};
Future<Uint8List?> photoBytes(String id) => _cache.putIfAbsent(id, () => Storage.readFile(id));

/// 사진을 골라 줄여 저장하고, 저장한 id들을 돌려준다
Future<List<String>> pickPhotos(BuildContext context) async {
  const images = XTypeGroup(label: '사진', extensions: ['jpg', 'jpeg', 'png', 'heic', 'heif', 'webp'], mimeTypes: ['image/*'], uniformTypeIdentifiers: ['public.image']);
  final files = await openFiles(acceptedTypeGroups: const [images]);
  if (files.isEmpty || !context.mounted) return const [];
  toast(context, '사진을 저장하는 중…', duration: const Duration(seconds: 30));
  final ids = <String>[];
  var fail = 0;
  for (final f in files) {
    final small = await shrinkPhoto(await f.readAsBytes());
    if (small == null) {
      fail++;
      continue;
    }
    final id = 'ph-${Store.uid()}';
    await Storage.putFile(id, small);
    _cache[id] = Future.value(small);
    ids.add(id);
  }
  if (context.mounted) {
    toast(context, fail > 0 ? '사진 ${fail}장은 열 수 없어 넣지 못했습니다' : '사진 ${ids.length}장을 넣었습니다');
  }
  return ids;
}

/// 사진 줄: 작은 사진들과 맨 끝의 '+ 사진'. 사진을 누르면 크게 보고 지울 수 있다
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.ids, required this.onChanged});

  /// 사진 id 목록 (이 목록을 그대로 고친다)
  final List<String> ids;
  final VoidCallback onChanged;

  static const double _size = 72;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final id in ids)
            GestureDetector(
              onTap: () async {
                final del = await push<bool>(context, _PhotoView(id: id), fullscreen: true);
                if (del != true) return;
                ids.remove(id);
                _cache.remove(id);
                await Storage.deleteFile(id);
                onChanged();
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: _size,
                  height: _size,
                  child: FutureBuilder(
                    future: photoBytes(id),
                    builder: (_, s) => s.data == null
                        ? const ColoredBox(color: Palette.track)
                        : Image.memory(s.data!, fit: BoxFit.cover, cacheWidth: 220, gaplessPlayback: true),
                  ),
                ),
              ),
            ),
          Semantics(
            button: true,
            label: '사진 추가',
            child: GestureDetector(
              onTap: () async {
                final got = await pickPhotos(context);
                if (got.isEmpty) return;
                ids.addAll(got);
                onChanged();
              },
              child: Container(
                width: _size,
                height: _size,
                decoration: BoxDecoration(
                  color: Palette.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Palette.line, width: 1.5),
                ),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    LineIcon(Ico.plus, size: 18, stroke: 2.2, color: Palette.muted),
                    SizedBox(height: 2),
                    Text('사진', style: TextStyle(fontSize: 12, color: Palette.muted)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
}

/// 사진 크게 보기. '사진 지우기'를 누르면 true
class _PhotoView extends StatelessWidget {
  const _PhotoView({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 6),
                child: Row(
                  children: [
                    const Expanded(child: Text('사진', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Palette.ink))),
                    IconBtn(paths: Ico.close, label: '닫기', onTap: () => Navigator.of(context).pop(false)),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder(
                  future: photoBytes(id),
                  builder: (_, s) => s.data == null
                      ? const Center(child: CircularProgressIndicator())
                      : InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(s.data!))),
                ),
              ),
              Footer(
                children: [
                  OutlinedButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('닫기')),
                  dangerButton('사진 지우기', () async {
                    final ok = await confirm(context, title: '사진 지우기', body: '이 사진을 지웁니다.', ok: '지우기', danger: true);
                    if (ok && context.mounted) Navigator.of(context).pop(true);
                  }),
                ],
              ),
            ],
          ),
        ),
      );
}
