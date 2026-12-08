// 작품: 도안 PDF 하나와 그 파트들, 작품 정보, 기호 설명, 참고 영상
import 'dart:ui' show Rect;

import 'package:pdfrx/pdfrx.dart';

import 'info.dart';
import 'part.dart';
import 'storage.dart';

/// 기호 설명 영역 하나: 쪽과 그 안의 사각형 (쪽 기준 0~1)
class Legend {
  Legend(this.page, this.area);

  final int page;
  final Rect area;
}

/// 참고 영상·링크. src: 'qr' | 'link' | 'manual'
class Video {
  Video({required this.url, this.title = '', this.page, required this.src, this.renamed = false});

  final String url;
  String title;
  final int? page;
  final String src;
  bool renamed;

  bool get isYoutube => RegExp(r'(^|//)(www\.|m\.)?(youtube\.com|youtu\.be)/', caseSensitive: false).hasMatch(url);
  String get host {
    final h = Uri.tryParse(url)?.host ?? '';
    return h.startsWith('www.') ? h.substring(4) : h;
  }

  String get name => title.isNotEmpty ? title : '${page != null ? '$page쪽 ' : ''}${isYoutube ? '영상' : '링크'}';

  /// 종류 · 어디서 왔는지 · 사이트
  String get sub {
    final kind = isYoutube ? '유튜브' : RegExp('영상|동영상|video', caseSensitive: false).hasMatch(title) ? '영상' : '링크';
    final from = page != null ? '$page쪽 ${src == 'qr' ? 'QR' : '링크'}' : '직접 추가';
    return '$kind · $from · $host';
  }

  Map<String, Object?> toJson() => {'url': url, 'title': title, 'page': page, 'src': src, 'renamed': renamed};
  static Video fromJson(Map j) => Video(
        url: '${j['url']}',
        title: '${j['title'] ?? ''}',
        page: (j['page'] as num?)?.toInt(),
        src: '${j['src'] ?? 'manual'}',
        renamed: j['renamed'] == true,
      );
}

class Project {
  Project({
    required this.id,
    required this.name,
    required this.size,
    required this.fileName,
    required this.fileSize,
    required this.pages,
    required this.created,
    PdfDocument? doc,
  }) : _doc = doc;

  final String id;
  String name;
  String size;
  final String fileName;

  /// PDF 파일 크기(바이트)와 쪽수. 목록에서 PDF를 열지 않고 보이도록 따로 둔다
  final int fileSize;
  final int pages;
  final int created;

  /// 마지막으로 뜨거나 고친 때 (홈 화면을 이 순서로 보여 준다)
  int updated = 0;

  /// 지금 시각을 마지막으로 다룬 때로 적는다
  void markUsed() => updated = DateTime.now().millisecondsSinceEpoch;
  final List<Part> parts = [];
  String? lastPartId;
  ProjectInfo info = ProjectInfo();

  /// 기호 설명 영역들 (여러 페이지·여러 군데)
  List<Legend> legends = [];

  /// 참고 영상·링크 목록과, 도안에서 한 번 찾아봤는지
  List<Video> videos = [];
  bool videosScanned = false;

  PdfDocument? _doc;
  Future<PdfDocument>? _opening;

  /// 도안 PDF. 처음 부를 때 저장소에서 읽어 연다 (작품마다 한 번)
  Future<PdfDocument> openDoc() {
    final d = _doc;
    if (d != null) return Future.value(d);
    return _opening ??= () async {
      try {
        final bytes = await Storage.readFile(id);
        if (bytes == null) throw StateError('도안 파일을 찾을 수 없습니다');
        final doc = await PdfDocument.openData(bytes, sourceName: fileName);
        _doc = doc;
        return doc;
      } catch (_) {
        _opening = null; // 다음에 다시 시도할 수 있게
        rethrow;
      }
    }();
  }

  /// 이어서 뜰 파트: 마지막에 뜬 파트(다 뜨지 않았으면), 아니면 처음으로 다 뜨지 않은 파트
  Part? get currentPart {
    if (parts.isEmpty) return null;
    for (final x in parts) {
      if (x.id == lastPartId && !x.done) return x;
    }
    for (final x in parts) {
      if (!x.done) return x;
    }
    return parts.last;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'size': size,
        'fileName': fileName,
        'fileSize': fileSize,
        'pages': pages,
        'created': created,
        'updated': updated,
        'lastPartId': lastPartId,
        'info': info.toJson(),
        'legends': [for (final l in legends) {'page': l.page, 'area': [l.area.left, l.area.top, l.area.width, l.area.height]}],
        'videos': [for (final v in videos) v.toJson()],
        'videosScanned': videosScanned,
        'parts': [for (final x in parts) x.toJson()],
      };

  static Project fromJson(Map<String, Object?> j) => Project(
        id: j['id']! as String,
        name: j['name']! as String,
        size: j['size'] as String? ?? '',
        fileName: j['fileName'] as String? ?? '',
        fileSize: j['fileSize'] as int? ?? 0,
        pages: j['pages']! as int,
        created: j['created'] as int? ?? 0,
      )
        ..updated = (j['updated'] as num?)?.toInt() ?? (j['created'] as num?)?.toInt() ?? 0
        ..lastPartId = j['lastPartId'] as String?
        ..info = ProjectInfo.fromJson(j['info'] as Map?)
        ..legends = [
          for (final l in (j['legends'] as List? ?? const []))
            Legend(
              ((l as Map)['page'] as num).toInt(),
              Rect.fromLTWH(
                ((l['area'] as List)[0] as num).toDouble(),
                ((l['area'] as List)[1] as num).toDouble(),
                ((l['area'] as List)[2] as num).toDouble(),
                ((l['area'] as List)[3] as num).toDouble(),
              ),
            ),
        ]
        ..videos = [for (final v in (j['videos'] as List? ?? const [])) Video.fromJson(v as Map)]
        ..videosScanned = j['videosScanned'] == true
        ..parts.addAll([for (final x in (j['parts'] as List? ?? const [])) Part.fromJson((x as Map).cast<String, Object?>())]);
}
