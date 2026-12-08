// 참고 영상 목록 (웹앱 sheets/videoui.js)
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/store.dart';
import '../data/video_prefetch.dart';
import '../logic/videos.dart';
import '../models/models.dart';
import 'common.dart';
import 'dialogs.dart';

/// 바깥 링크 열기: 유튜브는 유튜브 앱, 그 밖은 브라우저로
Future<void> openExternal(BuildContext context, String url) async {
  final u = Uri.tryParse(url);
  var ok = false;
  if (u != null) {
    try {
      ok = await launchUrl(u, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
  if (!ok && context.mounted) toast(context, '링크를 열지 못했습니다');
}

/// 도안에서 영상·링크를 찾아 목록을 바꾼다. 뒤에서 이미 찾는 중이면 그 결과를 기다린다
Future<void> runVideoScan(BuildContext context, Project proj, {bool again = false}) async {
  final f = VideoPrefetch.start(proj, again: again);
  final note = VideoPrefetch.progress[proj.id];
  var closed = false;
  final shown = VideoPrefetch.isRunning(proj);
  if (shown) {
    // 찾는 동안 띄워 두는 창
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Dialog(
          backgroundColor: const Color(0xFF2F3B33),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                const SizedBox(width: 14),
                Expanded(
                  child: note == null
                      ? const Text('도안에서 QR 코드와 링크를 찾는 중…', style: TextStyle(fontSize: 14, color: Colors.white))
                      : ValueListenableBuilder(
                          valueListenable: note,
                          builder: (_, v, _) => Text(
                            v == null ? '도안에서 QR 코드와 링크를 찾는 중…' : '도안에서 QR 코드와 링크를 찾는 중… ${v.$1}/${v.$2}쪽',
                            style: const TextStyle(fontSize: 14, color: Colors.white),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    ).whenComplete(() => closed = true);
  }
  final found = await f;
  if (shown && !closed && context.mounted) Navigator.of(context).pop();
  if (!context.mounted) return;
  if (found == null) {
    toast(context, 'QR 코드를 읽지 못했습니다');
    return;
  }
  if (shown) toast(context, found.isNotEmpty ? '영상·링크 ${found.length}개를 찾았습니다' : '도안에서 QR 코드나 링크를 찾지 못했습니다');
}

/// 링크를 물어서 목록에 더한다. 더했으면 true
Future<bool> addVideoLink(BuildContext context, Project proj) async {
  final url = await ask(context, '영상 링크', label: '유튜브 공유 버튼에서 복사한 주소를 붙여넣으세요', placeholder: 'https://youtu.be/…');
  if (url == null || !context.mounted) return false;
  if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(url)) {
    toast(context, 'http로 시작하는 주소를 넣어주세요');
    return false;
  }
  final title = await ask(context, '영상 이름', placeholder: '예: 코잡기 영상');
  proj.videos.add(Video(url: url, title: title ?? '', src: 'manual', renamed: title != null));
  Store.touch();
  return true;
}

/// 영상 하나의 이름 바꾸기·빼기. 바뀌었으면 true
Future<bool> editVideo(BuildContext context, Project proj, int i) async {
  final x = proj.videos[i];
  final a = await sheet(context, x.name, const [SheetItem('이름 바꾸기', 'rename'), SheetItem('목록에서 빼기', 'rm', danger: true)]);
  if (!context.mounted) return false;
  if (a == 'rename') {
    final n = await ask(context, '영상 이름', value: x.title);
    if (n == null) return false;
    x
      ..title = n
      ..renamed = true;
  } else if (a == 'rm') {
    proj.videos.removeAt(i);
  } else {
    return false;
  }
  Store.touch();
  return true;
}

/// 영상 버튼: 목록을 보여 주고 고르면 유튜브(또는 그 링크)로 연다
Future<void> videoMenu(BuildContext context, Project proj) async {
  if (!proj.videosScanned) await runVideoScan(context, proj);
  while (context.mounted) {
    final list = proj.videos;
    final v = await sheet<Object>(context, list.isNotEmpty ? '참고 영상 ${list.length}개' : '참고 영상 (아직 없음)', [
      for (final (i, x) in list.indexed) SheetItem(x.name, i, sub: x.sub),
      const SheetItem('+ 링크 직접 추가', 'add'),
      if (list.isNotEmpty) const SheetItem('목록 고치기 (이름 바꾸기·빼기)', 'edit'),
      const SheetItem('도안에서 다시 찾기', 'rescan'),
    ]);
    if (v == null || !context.mounted) return;
    if (v is int) return openExternal(context, list[v].url);
    if (v == 'rescan') {
      await runVideoScan(context, proj, again: true);
    } else if (v == 'add') {
      await addVideoLink(context, proj);
    } else if (v == 'edit') {
      final i = await sheet<int>(context, '어떤 영상을 고칠까요?', [for (final (k, x) in list.indexed) SheetItem(x.name, k)]);
      if (i != null && context.mounted) await editVideo(context, proj, i);
    }
  }
}
