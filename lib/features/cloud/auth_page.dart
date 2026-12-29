import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/utils/fa_num.dart';
import '../../core/widgets/app_buttons.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_inputs.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/feedback.dart';
import 'supabase_config_store.dart';

enum _AuthTab { login, signup, otp }

/// صفحه ورود ابری: ایمیل/رمز عبور و کد یک‌بارمصرف ایمیلی (OTP).
/// مسیر پیشنهادی: /auth
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final SupabaseConfigStore _store = SupabaseConfigStore.instance;
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _otpCode = TextEditingController();

  _AuthTab _tab = _AuthTab.login;
  bool _loading = true;
  bool _busy = false;
  bool _obscure = true;
  bool _otpSent = false;
  String? _errorFa;

  @override
  void initState() {
    super.initState();
    _store.addListener(_onStoreChanged);
    _bootstrap();
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    _email.dispose();
    _password.dispose();
    _otpCode.dispose();
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    await _store.load();
    if (_store.hasConfig) await _store.initializeIfConfigured();
    if (mounted) setState(() => _loading = false);
  }

  String? _validateEmail(String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return 'ایمیل را وارد کنید.';
    final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v);
    return ok ? null : 'ایمیل واردشده معتبر نیست.';
  }

  String? _validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'رمز عبور را وارد کنید.';
    if (_tab == _AuthTab.signup && v.length < 6) {
      return 'رمز عبور باید دست‌کم ۶ نویسه باشد.';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final client = _store.client;
    if (client == null) {
      setState(
        () => _errorFa =
            'اتصال ابری آماده نیست؛ ابتدا در تنظیمات ابری آن را فعال کنید.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _errorFa = null;
    });
    try {
      final email = _email.text.trim();
      switch (_tab) {
        case _AuthTab.login:
          await client.auth.signInWithPassword(
            email: email,
            password: _password.text,
          );
          if (mounted) AppToast.show(context, 'با موفقیت وارد شدید.');
        case _AuthTab.signup:
          final res = await client.auth.signUp(
            email: email,
            password: _password.text,
          );
          if (mounted) {
            AppToast.show(
              context,
              res.session == null
                  ? 'حساب ساخته شد؛ برای فعال‌سازی، ایمیل تأیید را بررسی کنید.'
                  : 'حساب ساخته و وارد شدید.',
            );
          }
        case _AuthTab.otp:
          if (!_otpSent) {
            await client.auth.signInWithOtp(email: email);
            if (mounted) {
              setState(() => _otpSent = true);
              AppToast.show(context, 'کد ورود به ایمیل شما ارسال شد.');
            }
          } else {
            final code = FaNum.toLatin(_otpCode.text.trim());
            if (code.length < 6) {
              setState(
                () => _errorFa = 'کد ۶ رقمی ارسال‌شده را کامل وارد کنید.',
              );
              return;
            }
            await client.auth.verifyOTP(
              email: email,
              token: code,
              type: OtpType.email,
            );
            if (mounted) AppToast.show(context, 'با موفقیت وارد شدید.');
          }
      }
    } catch (e) {
      if (mounted) setState(() => _errorFa = cloudErrorFa(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() => _busy = true);
    try {
      await _store.client?.auth.signOut();
      if (mounted) AppToast.show(context, 'از حساب ابری خارج شدید.');
    } catch (e) {
      if (mounted) {
        AppToast.show(context, cloudErrorFa(e), success: false);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return PageScaffold(
      title: 'حساب ابری',
      subtitle: 'ورود برای همگام‌سازی بین دستگاه‌ها',
      icon: HugeIcons.strokeRoundedCloud,
      showBackButton: true,
      showGlobalSearch: false,
      child: _loading
          ? const CloudSkeleton(rows: 2)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CloudEntrance(
                  index: 0,
                  child: CloudOfflineBanner(store: _store),
                ),
                const SizedBox(height: 16),
                if (!_store.hasConfig)
                  CloudEntrance(index: 1, child: _notConfigured(pal))
                else if (_store.isSignedIn)
                  CloudEntrance(index: 1, child: _signedIn(pal))
                else
                  CloudEntrance(index: 1, child: _authForm(pal)),
              ],
            ),
    );
  }

  Widget _notConfigured(AppPalette pal) {
    return AppCard(
      child: EmptyState(
        compact: true,
        icon: HugeIcons.strokeRoundedCloudOff,
        title: 'اتصال ابری تنظیم نشده است',
        description:
            'برای ورود و همگام‌سازی، ابتدا آدرس سرور و کلید عمومی Supabase را در تنظیمات ابری وارد کنید. برنامه بدون آن هم به‌صورت آفلاین کار می‌کند.',
        action: SolidButton(
          label: 'رفتن به تنظیمات ابری',
          icon: HugeIcons.strokeRoundedSettings01,
          onPressed: () => context.push('/cloud-settings'),
        ),
      ),
    );
  }

  Widget _signedIn(AppPalette pal) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: pal.successSoft,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                    size: 28,
                    color: pal.success,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'وارد حساب ابری هستید',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: pal.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        _store.currentUserEmail ?? '',
                        style: TextStyle(
                          fontSize: 12,
                          color: pal.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              CloudStatusChip(status: _store.status),
            ],
          ),
          const SizedBox(height: 16),
          SolidButton(
            label: 'مدیریت همگام‌سازی',
            icon: HugeIcons.strokeRoundedCloudUpload,
            onPressed: () => context.push('/cloud-settings'),
          ),
          const SizedBox(height: 10),
          SolidButton(
            label: 'خروج از حساب',
            icon: HugeIcons.strokeRoundedLogout01,
            outlined: true,
            loading: _busy,
            onPressed: _busy ? null : _signOut,
          ),
        ],
      ),
    );
  }

  Widget _authForm(AppPalette pal) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Image.asset(
                'assets/icons3d/backup.webp',
                width: 92,
                height: 92,
                cacheWidth: 184,
                cacheHeight: 184,
                errorBuilder: (_, __, ___) => HugeIcon(
                  icon: HugeIcons.strokeRoundedCloud,
                  size: 64,
                  color: pal.primary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              switch (_tab) {
                _AuthTab.login => 'ورود به حساب',
                _AuthTab.signup => 'ساخت حساب جدید',
                _AuthTab.otp => 'ورود با کد یک‌بارمصرف',
              },
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lalezar',
                fontSize: 22,
                color: pal.textPrimary,
              ),
            ),
            const SizedBox(height: 16),
            _tabBar(pal),
            const SizedBox(height: 18),
            Directionality(
              textDirection: TextDirection.ltr,
              child: AppTextField(
                controller: _email,
                label: 'ایمیل',
                hint: 'you@example.com',
                icon: HugeIcons.strokeRoundedMail01,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
                textInputAction: TextInputAction.next,
              ),
            ),
            if (_tab != _AuthTab.otp) ...[
              const SizedBox(height: 14),
              Directionality(
                textDirection: TextDirection.ltr,
                child: AppTextField(
                  controller: _password,
                  label: 'رمز عبور',
                  hint: '••••••••',
                  icon: HugeIcons.strokeRoundedLock,
                  obscure: _obscure,
                  validator: _validatePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  suffix: IconButton(
                    tooltip: _obscure ? 'نمایش رمز' : 'پنهان‌کردن رمز',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: HugeIcon(
                      icon: _obscure
                          ? HugeIcons.strokeRoundedView
                          : HugeIcons.strokeRoundedViewOff,
                      size: 20,
                      color: pal.textMuted,
                    ),
                  ),
                ),
              ),
            ],
            if (_tab == _AuthTab.otp && _otpSent) ...[
              const SizedBox(height: 14),
              Directionality(
                textDirection: TextDirection.ltr,
                child: AppTextField(
                  controller: _otpCode,
                  label: 'کد ورود',
                  hint: '123456',
                  icon: HugeIcons.strokeRoundedKey01,
                  keyboardType: TextInputType.number,
                  helper: 'کد ۶ رقمی به ایمیل شما ارسال شد.',
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
              ),
            ],
            if (_errorFa != null) ...[
              const SizedBox(height: 16),
              CloudErrorView(message: _errorFa!, onRetry: _submit),
            ],
            const SizedBox(height: 20),
            CloudPressable(
              onTap: _busy ? null : _submit,
              child: SolidButton(
                label: switch (_tab) {
                  _AuthTab.login => 'ورود',
                  _AuthTab.signup => 'ساخت حساب',
                  _AuthTab.otp =>
                    _otpSent ? 'تأیید کد و ورود' : 'ارسال کد ورود',
                },
                icon: HugeIcons.strokeRoundedLogin01,
                loading: _busy,
                onPressed: _busy ? null : _submit,
              ),
            ),
            if (_tab == _AuthTab.otp && _otpSent) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _otpSent = false;
                        _otpCode.clear();
                      }),
                child: const Text('ارسال دوباره کد'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tabBar(AppPalette pal) {
    Widget tab(_AuthTab value, String label, List<List<dynamic>> icon) {
      final selected = _tab == value;
      return Expanded(
        child: CloudPressable(
          onTap: () => setState(() {
            _tab = value;
            _errorFa = null;
          }),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected
                  ? (pal.isDark ? const Color(0xFFBFE35C) : pal.primaryDeep)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(
                  icon: icon,
                  size: 16,
                  color: selected
                      ? (pal.isDark ? Colors.white : pal.primaryBright)
                      : pal.textMuted,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : pal.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: pal.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: pal.border),
      ),
      child: Row(
        children: [
          tab(_AuthTab.login, 'ورود', HugeIcons.strokeRoundedLogin01),
          tab(_AuthTab.signup, 'ثبت‌نام', HugeIcons.strokeRoundedUserAdd01),
          tab(_AuthTab.otp, 'کد یک‌بارمصرف', HugeIcons.strokeRoundedKey01),
        ],
      ),
    );
  }
}
