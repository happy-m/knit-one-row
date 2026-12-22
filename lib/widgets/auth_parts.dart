// 로그인·가입·비밀번호 찾기 화면이 같이 쓰는 조각: 오류 문구, 비밀번호 규칙, 입력 칸, 한 단계 실행
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../theme.dart';
import 'common.dart';

final emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
const minPassword = 8;
const passwordRule = '$minPassword자 이상, 영문과 숫자를 섞어서';

String? checkEmail(String s) => emailRe.hasMatch(s.trim()) ? null : '이메일 주소를 확인해 주세요.';

/// 새 비밀번호 규칙. 맞으면 null
String? checkNewPassword(String pw, String again) {
  if (pw.length < minPassword || !RegExp(r'[A-Za-z]').hasMatch(pw) || !RegExp(r'\d').hasMatch(pw)) {
    return '비밀번호는 $passwordRule 적어 주세요.';
  }
  if (pw != again) return '비밀번호 두 칸이 서로 달라요.';
  return null;
}

String? checkCode(String s) => RegExp(r'^\d{6}$').hasMatch(s.trim()) ? null : '메일로 받은 숫자 6자리를 적어 주세요.';

/// 서버 오류를 사람 말로
String authMessage(Object e) {
  if (e is! AuthException) return '서버에 연결하지 못했습니다. 인터넷 연결을 확인해 주세요. ($e)';
  switch (e.code) {
    case 'invalid_credentials':
      return '이메일이나 비밀번호가 맞지 않아요.';
    case 'email_not_confirmed':
      return '아직 가입 확인이 안 됐어요. 메일로 받은 코드로 가입을 끝내 주세요.';
    case 'user_already_exists' || 'email_exists':
      return '이미 가입된 이메일이에요. 로그인해 주세요.';
    case 'weak_password':
      return '비밀번호가 너무 쉬워요. $passwordRule 적어 주세요.';
    case 'same_password':
      return '지금 비밀번호와 같아요. 다른 비밀번호를 적어 주세요.';
    case 'otp_expired':
      return '코드가 맞지 않거나 시간이 지났어요. 다시 받아 주세요.';
    case 'signup_disabled':
      return '지금은 가입을 받지 않아요.';
    case 'email_address_invalid':
      return '이 이메일 주소로는 가입할 수 없어요. 주소를 확인해 주세요.';
    case 'email_address_not_authorized':
      return '아직 이 이메일로는 메일을 보낼 수 없어요. (메일 서버 준비 중)';
    case 'over_email_send_rate_limit' || 'over_request_rate_limit':
      return '너무 자주 요청했어요. 잠시 뒤에 다시 해 주세요.';
  }
  if (e.statusCode == '429') return '너무 자주 요청했어요. 잠시 뒤에 다시 해 주세요.';
  return e.message;
}

/// 바쁨·오류·안내를 가진 화면 상태. run()으로 서버 일을 하면 오류를 알아서 보여 준다
mixin AuthForm<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;
  String? info;

  void fail(String msg) => setState(() {
        error = msg;
        info = null;
      });

  Future<void> run(Future<void> Function() job) async {
    setState(() {
      busy = true;
      error = null;
      info = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => error = authMessage(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// 안내·오류 문구 (목록 끝에 붙인다)
  List<Widget> messages() => [
        if (info != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(info!, style: const TextStyle(color: Palette.ink, fontSize: 14, height: 1.5)),
          ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(error!, style: const TextStyle(color: Palette.mark, fontSize: 14, height: 1.5)),
          ),
      ];
}

class EmailField extends StatelessWidget {
  const EmailField({super.key, required this.controller, this.enabled = true, this.onSubmitted});

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Field(
        label: '이메일',
        child: TextField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email, AutofillHints.username],
          autocorrect: false,
          style: inputStyle,
          decoration: inputDecoration(hint: 'name@example.com'),
          textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        ),
      );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    this.label = '비밀번호',
    this.hint,
    this.enabled = true,
    this.isNew = false,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool enabled;

  /// 새로 정하는 비밀번호 (자동 완성에 알린다)
  final bool isNew;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _show = false;

  @override
  Widget build(BuildContext context) => Field(
        label: widget.label,
        hint: widget.hint,
        child: TextField(
          controller: widget.controller,
          enabled: widget.enabled,
          obscureText: !_show,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: [widget.isNew ? AutofillHints.newPassword : AutofillHints.password],
          style: inputStyle,
          decoration: inputDecoration().copyWith(
            suffixIcon: IconButton(
              tooltip: _show ? '가리기' : '보기',
              icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Palette.muted),
              onPressed: () => setState(() => _show = !_show),
            ),
          ),
          textInputAction: widget.onSubmitted == null ? TextInputAction.next : TextInputAction.done,
          onSubmitted: widget.onSubmitted == null ? null : (_) => widget.onSubmitted!(),
        ),
      );
}

class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.controller, required this.hint, this.enabled = true, this.onSubmitted});

  final TextEditingController controller;
  final String hint;
  final bool enabled;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) => Field(
        label: '메일로 받은 코드 6자리',
        hint: hint,
        child: TextField(
          controller: controller,
          enabled: enabled,
          autofocus: true,
          keyboardType: TextInputType.number,
          autofillHints: const [AutofillHints.oneTimeCode],
          maxLength: 6,
          style: numStyle(size: 22),
          decoration: inputDecoration(hint: '000000').copyWith(counterText: ''),
          textInputAction: onSubmitted == null ? TextInputAction.next : TextInputAction.done,
          onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
        ),
      );
}

/// 동그라미 체크 한 줄 (로그인 유지, 약관 동의)
class CheckRow extends StatelessWidget {
  const CheckRow({super.key, required this.value, required this.label, required this.onChanged, this.bold = false, this.trailing});

  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;
  final bool bold;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            children: [
              Icon(
                value ? Icons.check_circle : Icons.radio_button_unchecked,
                color: value ? Palette.mocha : Palette.line,
                size: 24,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 15, color: Palette.ink, fontWeight: bold ? FontWeight.w700 : FontWeight.w400),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      );
}

/// 화면 틀: 머리 + 스크롤되는 내용 + (안내·오류) + 아래 버튼
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.sub,
    required this.children,
    required this.button,
    required this.onPressed,
    this.busy = false,
    this.notes = const [],
  });

  final String title;
  final String sub;
  final List<Widget> children;

  /// 버튼 바로 위에 늘 보이게 두는 안내·오류 (스크롤에 묻히지 않게)
  final List<Widget> notes;
  final String button;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: Header(title: title, sub: sub),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: AutofillGroup(
                  child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: children),
                ),
              ),
              if (notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: notes),
                ),
              Footer(children: [
                FilledButton(onPressed: busy ? null : onPressed, child: Text(busy ? '기다리는 중…' : button)),
              ]),
            ],
          ),
        ),
      );
}

/// 글자 링크 여러 개를 한 줄 가운데에
class LinkRow extends StatelessWidget {
  const LinkRow({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(width: 20),
            children[i],
          ],
        ],
      );
}

/// 긴 글(약관·처리방침)을 읽는 화면
class DocScreen extends StatelessWidget {
  const DocScreen({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: Header(title: title, sub: '뜨개한단'),
        body: SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [SelectableText(text, style: const TextStyle(fontSize: 14, color: Palette.ink, height: 1.7))],
          ),
        ),
      );
}
