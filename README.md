# 뜨개한단 (Knit One Row) · Flutter

웹앱 [knit-app](https://github.com/happy-m/knit-app)을 Flutter로 옮기는 저장소.

- 웹에서 보기: https://happy-m.github.io/knit-one-row/
- 안드로이드 설치 파일: https://happy-m.github.io/knit-one-row/knit-one-row.apk

`main`에 올리면 GitHub Actions가 웹 버전과 APK를 만들어 위 주소에 올린다.
`android/`, `web/` 폴더는 빌드할 때 `flutter create`로 만들기 때문에 저장소에는 `lib/`와 `pubspec.yaml`만 둔다.

PC에서 실행: `flutter create --platforms=android,web,windows .` 를 한 번 실행한 뒤 `flutter run`.
