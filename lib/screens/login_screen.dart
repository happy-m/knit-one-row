// 로그인: 이메일을 적으면 6자리 코드를 메일로 보내고, 그 코드를 적으면 들어간다.
// 처음인 이메일이면 그대로 가입된다 (비밀번호 없음). 메일 속 링크를 눌러도 들어간다
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../data/cloud.dart';
import '../theme.dart';
import '../widgets/common.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;
  String? _error;

  void _onAuth() {
    // 메일 속 링크로 들어왔으면 이 화면은 닫는다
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
    _code.dispose();
    super.dispose();
  }

  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!_emailRe.hasMatch(email)) {
      setState(() => _error = '이메일 주소를 확인해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Cloud.sendCode(email);
      if (mounted) setState(() => _sent = true);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } catch (e) {
      if (mounted) setState(() => _error = '메일을 보내지 못했습니다. 인터넷 연결을 확인해 주세요. ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify() async {
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _error = '메일로 받은 숫자 6자리를 적어 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Cloud.verify(_email.text, code);
      if (mounted) {
        toast(context, '로그인했어요. 작품을 서버에 저장합니다.');
        Navigator.of(context).maybePop();
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } catch (e) {
      if (mounted) setState(() => _error = '로그인하지 못했습니다. ($e)');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(AuthException e) {
    switch (e.code) {
      case 'email_address_invalid':
        return '이 이메일 주소로는 보낼 수 없어요. 주소를 확인해 주세요.';
      case 'email_address_not_authorized':
        return '아직 이 이메일로는 메일을 보낼 수 없어요. (메일 서버 준비 중)';
      case 'over_email_send_rate_limit' || 'over_request_rate_limit':
        return '메일을 너무 자주 요청했어요. 잠시 뒤에 다시 해 주세요.';
      case 'otp_expired':
        return '코드가 맞지 않거나 시간이 지났어요. 다시 받아 주세요.';
    }
    if (e.statusCode == '429') return '메일을 너무 자주 요청했어요. 잠시 뒤에 다시 해 주세요.';
    return e.message;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const Header(title: '로그인', sub: '이메일로 받은 코드로 들어가요'),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                children: [
                  const Text(
                    '로그인하면 작품과 진행 기록이 서버에도 저장돼요. 폰을 바꾸거나 앱을 지웠다 깔아도 다시 받아 올 수 있어요.\n(도안 PDF는 아직 폰 안에만 저장돼요.)',
                    style: hintStyle,
                  ),
                  const SizedBox(height: 16),
                  Field(
                    label: '이메일',
                    hint: '처음이면 이 이메일로 가입돼요. 비밀번호는 없어요.',
                    child: TextField(
                      controller: _email,
                      enabled: !_sent && !_busy,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      style: inputStyle,
                      decoration: inputDecoration(hint: 'name@example.com'),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  if (_sent) ...[
                    Field(
                      label: '코드 6자리',
                      hint: '${_email.text.trim()}로 메일을 보냈어요. 메일 속 숫자를 적거나, 링크를 눌러도 돼요. 10분 안에 써 주세요.',
                      child: TextField(
                        controller: _code,
                        enabled: !_busy,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        maxLength: 6,
                        style: numStyle(size: 22),
                        decoration: inputDecoration(hint: '000000').copyWith(counterText: ''),
                        onSubmitted: (_) => _verify(),
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: LinkButton(
                        label: '이메일 다시 적기',
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                  _sent = false;
                                  _code.clear();
                                  _error = null;
                                }),
                      ),
                    ),
                  ],
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_error!, style: const TextStyle(color: Palette.mark, fontSize: 14)),
                    ),
                ],
              ),
            ),
            Footer(children: [
              FilledButton(
                onPressed: _busy ? null : (_sent ? _verify : _send),
                child: Text(_busy ? '기다리는 중…' : (_sent ? '로그인' : '코드 받기')),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
