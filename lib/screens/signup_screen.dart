// 회원가입: 이메일(아이디) + 비밀번호 + 필수 동의 → 메일로 받은 6자리 코드로 확인하면 가입이 끝나고 로그인된다.
// 동의한 항목·약관 버전·시각은 계정 기록(user metadata)에 남긴다
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/cloud.dart';
import '../data/terms.dart';
import '../theme.dart';
import '../widgets/auth_parts.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, this.email = '', this.confirmOnly = false});

  final String email;

  /// 가입은 했는데 확인을 못 끝낸 사람: 코드만 다시 받는다
  final bool confirmOnly;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> with AuthForm {
  late final _email = TextEditingController(text: widget.email);
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  final _code = TextEditingController();
  final _agreed = <String>{};
  late bool _codeStep = widget.confirmOnly;

  bool get _allAgreed => _agreed.length == consents.length;

  void _onAuth() {
    // 메일 속 링크로 가입이 끝났으면 닫는다
    if (Cloud.user != null && mounted) Navigator.of(context).maybePop();
  }

  @override
  void initState() {
    super.initState();
    Cloud.changed.addListener(_onAuth);
    if (widget.confirmOnly) WidgetsBinding.instance.addPostFrameCallback((_) => _resend());
  }

  @override
  void dispose() {
    Cloud.changed.removeListener(_onAuth);
    _email.dispose();
    _pw.dispose();
    _pw2.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    final bad = checkEmail(_email.text) ??
        checkNewPassword(_pw.text, _pw2.text) ??
        (_allAgreed ? null : '필수 항목에 모두 동의해 주세요.');
    if (bad != null) return fail(bad);
    await run(() async {
      final consent = <String, Object>{
        'version': termsVersion,
        'at': DateTime.now().toUtc().toIso8601String(),
        for (final c in consents) c.key: true,
        'privacy_notice': termsVersion, // 개인정보 수집·이용 안내를 본 버전
      };
      final inNow = await Cloud.signUp(_email.text, _pw.text, consent);
      if (!mounted) return;
      if (inNow) {
        toast(context, '가입했어요. 작품을 서버에 저장합니다.');
        Navigator.of(context).maybePop();
      } else {
        setState(() => _codeStep = true);
      }
    });
  }

  Future<void> _confirm() async {
    final bad = checkCode(_code.text);
    if (bad != null) return fail(bad);
    await run(() async {
      await Cloud.confirmSignup(_email.text, _code.text);
      if (!mounted) return;
      toast(context, '가입했어요. 작품을 서버에 저장합니다.');
      Navigator.of(context).maybePop();
    });
  }

  Future<void> _resend() async {
    final bad = checkEmail(_email.text);
    if (bad != null) return fail(bad);
    await run(() async {
      await Cloud.resendSignup(_email.text);
      if (mounted) setState(() => info = '확인 메일을 다시 보냈어요.');
    });
  }

  void _toggle(String key, bool on) => setState(() => on ? _agreed.add(key) : _agreed.remove(key));

  Future<void> _read(Consent c) => showSheet<void>(context, c.title, (ctx) => [
        Text(c.body!(), style: const TextStyle(fontSize: 14, color: Palette.ink, height: 1.6)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () {
            _toggle(c.key, true);
            Navigator.of(ctx).pop();
          },
          child: const Text('동의해요'),
        ),
      ]);

  List<Widget> _form() => [
        EmailField(controller: _email, enabled: !busy),
        PasswordField(controller: _pw, hint: passwordRule, isNew: true, enabled: !busy),
        PasswordField(controller: _pw2, label: '비밀번호 한 번 더', isNew: true, enabled: !busy),
        const SizedBox(height: 8),
        CardBox(
          child: Column(
            children: [
              CheckRow(
                value: _allAgreed,
                label: '모두 동의해요',
                bold: true,
                onChanged: busy
                    ? null
                    : (v) => setState(() => v ? _agreed.addAll(consents.map((c) => c.key)) : _agreed.clear()),
              ),
              const Divider(height: 1, color: Palette.line),
              for (final c in consents)
                CheckRow(
                  value: _agreed.contains(c.key),
                  label: c.title,
                  onChanged: busy ? null : (v) => _toggle(c.key, v),
                  trailing: c.body == null ? null : LinkButton(label: '보기', onTap: () => _read(c)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        CardBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('개인정보 수집·이용 안내',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Palette.ink)),
              const SizedBox(height: 6),
              const Text(
                '이메일, 비밀번호(암호화), 작품 정보, 로그인 기록을 회원 탈퇴 때까지 보관해요. 서버는 Supabase(서울), 메일은 Gmail을 써요. 가입에 꼭 필요한 정보라 동의 대신 안내로 알려 드려요.',
                style: hintStyle,
              ),
              LinkRow(children: [
                LinkButton(label: '안내 자세히', onTap: () => push<void>(context, DocScreen(title: '개인정보 수집·이용 안내', text: privacyNotice))),
                LinkButton(label: '개인정보 처리방침', onTap: () => push<void>(context, DocScreen(title: '개인정보 처리방침', text: privacyPolicyText))),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 8),
        const Text('가입하지 않아도 로그인 없이 앱은 그대로 쓸 수 있어요.', style: hintStyle),
      ];

  List<Widget> _codeForm() => [
        EmailField(controller: _email, enabled: false),
        CodeField(
          controller: _code,
          enabled: !busy,
          hint: '${_email.text.trim()}로 가입 확인 메일을 보냈어요. 메일 속 링크를 이 기기에서 눌러도 돼요.',
          onSubmitted: _confirm,
        ),
        LinkRow(
          children: [
            LinkButton(label: '메일 다시 보내기', onTap: busy ? null : _resend),
            if (!widget.confirmOnly)
              LinkButton(
                label: '처음부터 다시',
                onTap: busy
                    ? null
                    : () => setState(() {
                          _codeStep = false;
                          _code.clear();
                          error = null;
                          info = null;
                        }),
              ),
          ],
        ),
      ];

  @override
  Widget build(BuildContext context) => AuthPage(
        title: '회원가입',
        sub: _codeStep ? '메일로 받은 코드로 가입을 끝내요' : '이메일이 아이디예요',
        button: _codeStep ? '가입 끝내기' : '가입하기',
        busy: busy,
        notes: messages(),
        onPressed: _codeStep ? _confirm : _signup,
        children: [
          ...(_codeStep ? _codeForm() : _form()),
        ],
      );
}
