import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/providers/db_bound_provider.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/business_settings.dart';
import '../../../../data/models/employee.dart';
import '../../../../data/repositories/settings_repository.dart';

/// تنظیمات ظاهری و اطلاعات مجموعه.
class SettingsProvider extends DbBoundProvider {
  SettingsProvider(this._repository, AppDatabase db) : super(db) {
    load();
  }

  final SettingsRepository _repository;

  BusinessSettings? _settings;
  bool _loading = true;
  String _paletteId = 'light';
  Offset? themeSplashOrigin;
  int themeChangeCount = 0;
  String _formThemeId = 'pastel_pink';
  bool _saving = false;
  bool _navSoundEnabled = true;

  BusinessSettings? get settings => _settings;
  bool get loading => _loading;
  bool get saving => _saving;
  bool get navSoundEnabled => _navSoundEnabled;
  AppPalette get palette => AppPalette.byId(_paletteId);
  AppFormTheme get formTheme => AppFormTheme.byId(_formThemeId);
  Color get formAccentColor => formTheme.accent;
  String get formThemeId => _formThemeId;
  String get paletteId => _paletteId;
  String get ownerName =>
      _settings?.name.isNotEmpty == true ? _settings!.name : 'مدیر کسب‌وکار';
  String get ownerRole => 'مدیر مجموعه';
  int get totalUnread => 0;

  BookingRules get rules => _settings?.bookingRules ?? const BookingRules();
  Map<int, List<Shift>> get workingHours => _settings?.workingHours ?? const {};
  List<int> get holidays => _settings?.holidays ?? const [];
  List<ScheduleException> get scheduleExceptions =>
      _settings?.scheduleExceptions ?? const [];
  SmsProviderSettings get smsProvider =>
      _settings?.smsProvider ?? const SmsProviderSettings();
  NotificationSettings get notifications =>
      _settings?.notifications ?? const NotificationSettings();

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      _paletteId = AppPalette.byId(
        prefs.getString('datetime_palette') ?? 'light',
      ).id;
      _formThemeId = AppFormTheme.byId(
        prefs.getString('datetime_form_theme') ?? 'pastel_pink',
      ).id;
      _navSoundEnabled = prefs.getBool('datetime_nav_sound') ?? true;
      _settings = await _repository.fetchSettings();
    } catch (error, stackTrace) {
      debugPrint('Settings load failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      _settings = db.settings;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  @override
  void onDatabaseChanged() {
    _settings = db.settings;
    notifyListeners();
  }

  Future<void> setPalette(String id, {Offset? splashOrigin}) async {
    if (AppPalette.byId(id).id == _paletteId) return;
    themeSplashOrigin = splashOrigin;
    themeChangeCount++;
    _paletteId = AppPalette.byId(id).id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('datetime_palette', _paletteId);
  }

  Future<void> setFormTheme(String id) async {
    _formThemeId = AppFormTheme.byId(id).id;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('datetime_form_theme', _formThemeId);
  }

  Future<void> setNavSoundEnabled(bool enabled) async {
    _navSoundEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('datetime_nav_sound', enabled);
  }

  Future<void> saveBusiness(
    BusinessSettings settings, {
    String? logTitle,
    String? logDescription,
  }) async {
    _saving = true;
    notifyListeners();
    try {
      await _repository.saveSettings(
        settings,
        logTitle: logTitle,
        logDescription: logDescription,
      );
      _settings = db.settings;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  Future<void> updateRules(BookingRules rules) async {
    final current = _settings;
    if (current == null) return;
    await _repository.saveSettings(
      current.copyWith(bookingRules: rules),
      logTitle: 'تغییر قواعد رزرو',
      logDescription: 'قواعد لغو و جابه‌جایی نوبت به‌روزرسانی شد.',
    );
    _settings = db.settings;
    notifyListeners();
  }

  Future<void> updateNotifications(NotificationSettings notifications) async {
    final current = _settings;
    if (current == null) return;
    await _repository.saveSettings(
      current.copyWith(notifications: notifications),
      logTitle: 'تغییر تنظیمات اطلاع‌رسانی',
      logDescription: 'تنظیمات پیامک‌های خودکار به‌روزرسانی شد.',
    );
    _settings = db.settings;
    notifyListeners();
  }

  Future<void> updateWorkingHours(
    Map<int, List<Shift>> hours, {
    List<int>? holidays,
  }) async {
    final current = _settings;
    if (current == null) return;
    await _repository.saveSettings(
      current.copyWith(
        workingHours: hours,
        workSchedules: hours,
        holidays: holidays ?? current.holidays,
      ),
      logTitle: 'تغییر ساعت کاری',
      logDescription: 'شیفت‌های کاری و روزهای تعطیل به‌روزرسانی شد.',
    );
    _settings = db.settings;
    notifyListeners();
  }

  Future<void> updateScheduleExceptions(
    List<ScheduleException> exceptions,
  ) async {
    final current = _settings;
    if (current == null) return;
    await _repository.saveSettings(
      current.copyWith(scheduleExceptions: List.unmodifiable(exceptions)),
      logTitle: 'تغییر محدودیت‌های تقویم',
      logDescription: 'تعطیلات و ساعات ویژه تاریخ‌دار به‌روزرسانی شد.',
    );
    _settings = db.settings;
    notifyListeners();
  }

  Future<void> updateProvider(
    SmsProviderSettings provider, {
    String? logTitle,
    String? logDescription,
  }) async {
    final current = _settings;
    if (current == null) return;
    await _repository.saveSettings(
      current.copyWith(smsProvider: provider),
      logTitle: logTitle ?? 'به‌روزرسانی پنل پیامک',
      logDescription: logDescription ?? 'تنظیمات پنل پیامک ذخیره شد.',
    );
    _settings = db.settings;
    notifyListeners();
  }
}
