// 로그인 (이메일 + 비밀번호 + 로그인 상태 유지), 비밀번호 찾기 (메일 코드 + 새 비밀번호),
// 재설정 링크로 들어왔을 때의 새 비밀번호 화면. 회원가입은 signup_screen.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/cloud.dart';
import '../widgets/auth_parts.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with AuthForm {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _keep = true;
  bool _unconfirmed = false;

  void _onAuth() {
    // 다른 화면(가입·코드)에서 로그인됐으면 이 화면도 닫는다
    if (Cloud.user != null && mounted) Navigator.of(context).maybePop();
  }

  @override
  void initState() {
    super.initState();
    Cloud.changed.addListener(_onAuth);
  }

  @override
  void dispose() {
    Cloud.changed.removeListener(_onAuth);
    _email.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final bad = checkEmail(_email.text) ?? (_pw.text.isEmpty ? '비밀번호를 적어 주세요.' : null);
    if (bad != null) return fail(bad);
    _unconfirmed = false;
    await run(() async {
      try {
        await Cloud.signIn(_email.text, _pw.text, keep: _keep);
      } on AuthException catch (e) {
        if (e.code == 'email_not_confirmed') _unconfirmed = true;
        rethrow;
      }
      if (!mounted) return;
      toast(context, '로그인했어요. 작품을 서버에 저장합니다.');
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: '로그인',
        sub: '이메일과 비밀번호로 들어가요',
        button: '로그인',
        busy: busy,
        notes: messages(),
        onPressed: _login,
        children: [
          const Text(
            '로그인하면 작품과 진행 기록이 서버에도 저장돼요. 폰을 바꾸거나 앱을 지웠다 깔아도 다시 받아 올 수 있어요.\n(도안 PDF는 아직 폰 안에만 저장돼요.)',
            style: hintStyle,
          ),
          const SizedBox(height: 16),
          EmailField(controller: _email, enabled: !busy),
          PasswordField(controller: _pw, enabled: !busy, onSubmitted: _login),
          CheckRow(
            value: _keep,
            label: '로그인 상태 유지',
            onChanged: busy ? null : (v) => setState(() => _keep = v),
          ),
          LinkRow(
            children: [
              LinkButton(
                label: '회원가입',
                onTap: busy ? null : () => push<void>(context, SignupScreen(email: _email.text.trim())),
              ),
              LinkButton(
                label: '비밀번호를 잊었어요',
                onTap: busy ? null : () => push<void>(context, ResetScreen(email: _email.text.trim())),
              ),
            ],
          ),
          if (_unconfirmed)
            Align(
              alignment: Alignment.centerLeft,
              child: LinkButton(
                label: '가입 확인 코드 다시 받기',
                onTap: busy
                    ? null
                    : () => push<void>(context, SignupScreen(email: _email.text.trim(), confirmOnly: true)),
              ),
            ),
        ],
      );
}

/// 비밀번호 찾기: 이메일 → 메일 속 코드 + 새 비밀번호
class ResetScreen extends StatefulWidget {
  const ResetScreen({super.key, this.email = ''});

  final String email;

  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends State<ResetScreen> with AuthForm {
  late final _email = TextEditingController(text: widget.email);
  final _code = TextEditingController();
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final bad = checkEmail(_email.text);
    if (bad != null) return fail(bad);
    await run(() async {
      await Cloud.resetPassword(_email.text);
      if (mounted) setState(() => _sent = true);
    });
  }

  Future<void> _save() async {
    final bad = checkCode(_code.text) ?? checkNewPassword(_pw.text, _pw2.text);
    if (bad != null) return fail(bad);
    await run(() async {
      await Cloud.recover(_email.text, _code.text, _pw.text);
      if (!mounted) return;
      toast(context, '비밀번호를 바꾸고 로그인했어요.');
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: '비밀번호 찾기',
        sub: _sent ? '메일로 받은 코드와 새 비밀번호를 적어요' : '가입한 이메일로 코드를 보내요',
        button: _sent ? '비밀번호 바꾸기' : '메일 보내기',
        busy: busy,
        notes: messages(),
        onPressed: _sent ? _save : _send,
        children: [
          EmailField(controller: _email, enabled: !busy && !_sent, onSubmitted: _sent ? null : _send),
          if (_sent) ...[
            CodeField(
              controller: _code,
              enabled: !busy,
              hint: '${_email.text.trim()}로 메일을 보냈어요. 메일 속 링크를 이 기기에서 눌러도 돼요.',
            ),
            PasswordField(controller: _pw, label: '새 비밀번호', hint: passwordRule, isNew: true, enabled: !busy),
            PasswordField(controller: _pw2, label: '새 비밀번호 한 번 더', isNew: true, enabled: !busy, onSubmitted: _save),
            LinkRow(
              children: [
                LinkButton(label: '메일 다시 보내기', onTap: busy ? null : _send),
                LinkButton(
                  label: '이메일 다시 적기',
                  onTap: busy
                      ? null
                      : () => setState(() {
                            _sent = false;
                            _code.clear();
                            error = null;
                          }),
                ),
              ],
            ),
          ],
        ],
      );
}

/// 재설정 메일 속 링크로 들어왔을 때 (이미 로그인된 상태): 새 비밀번호만 받는다
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> with AuthForm {
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();

  @override
  void dispose() {
    _pw.dispose();
    _pw2.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bad = checkNewPassword(_pw.text, _pw2.text);
    if (bad != null) return fail(bad);
    await run(() async {
      await Cloud.setPassword(_pw.text);
      if (!mounted) return;
      toast(context, '비밀번호를 바꿨어요.');
      Navigator.of(context).maybePop();
    });
  }

  @override
  Widget build(BuildContext context) => AuthPage(
        title: '새 비밀번호',
        sub: '앞으로 쓸 비밀번호를 정해요',
        button: '비밀번호 바꾸기',
        busy: busy,
        notes: messages(),
        onPressed: _save,
        children: [
          PasswordField(controller: _pw, label: '새 비밀번호', hint: passwordRule, isNew: true, enabled: !busy),
          PasswordField(controller: _pw2, label: '새 비밀번호 한 번 더', isNew: true, enabled: !busy, onSubmitted: _save),
        ],
      );
}
