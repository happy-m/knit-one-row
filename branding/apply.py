"""flutter create가 만든 web/ 위에 뜨개한단 아이콘·이름·시작 화면을 덮어쓴다 (빌드할 때 CI가 실행).
android/는 저장소에 들어 있지만, 아이콘을 바꿨을 때 다시 맞출 수 있게 같은 일을 한 번 더 한다."""
import pathlib
import re
import shutil

root = pathlib.Path(__file__).resolve().parent.parent
brand = root / 'branding'

# 웹: index.html, manifest.json, 아이콘, 시작 화면 그림
shutil.copytree(brand / 'web', root / 'web', dirs_exist_ok=True)

# 안드로이드: 앱 아이콘과 홈 화면에 보이는 이름
res = root / 'android' / 'app' / 'src' / 'main' / 'res'
shutil.copytree(brand / 'android', res, dirs_exist_ok=True)
manifest = root / 'android' / 'app' / 'src' / 'main' / 'AndroidManifest.xml'
text = manifest.read_text(encoding='utf-8')
text, n = re.subn(r'android:label="[^"]*"', 'android:label="뜨개한단"', text, count=1)
assert n == 1, 'AndroidManifest.xml에서 android:label을 찾지 못했습니다'
manifest.write_text(text, encoding='utf-8')
print('branding applied')
