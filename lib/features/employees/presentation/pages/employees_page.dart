import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import '../../../../core/widgets/animated_search_border.dart';

import '../../../../app/theme/app_palette.dart';
import '../../../../core/utils/fa_num.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/jalali.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/employee.dart';
import '../../../business/business_provider.dart';
import '../../../business/widgets.dart';

/// بخش پرسنل (مرحله ۴): فروش تیم این ماه، حضور امروز و عملکرد ماهانه هر نفر.
class EmployeesPage extends StatefulWidget {
  const EmployeesPage({super.key});

  @override
  State<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends State<EmployeesPage> {
  final _search = TextEditingController();
  String _query = '';

  Timer? _searchDebounce;

  void _onQueryChanged(String value) {
    _searchDebounce?.cancel();
    if (value.isEmpty) {
      if (_query.isNotEmpty) setState(() => _query = '');
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  /// 'all' | 'present' | 'leave' | 'title:<سمت/بخش>'
  String _filter = 'all';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  static String _digits(String value) =>
      FaNum.toLatin(value).replaceAll(RegExp(r'\D'), '');

  static List<List<dynamic>> _titleIcon(String title) {
    if (title.contains('فروش')) return HugeIcons.strokeRoundedStore01;
    if (title.contains('فنی') || title.contains('تکنسین')) {
      return HugeIcons.strokeRoundedSettings01;
    }
    if (title.contains('پشتیبانی')) {
      return HugeIcons.strokeRoundedCustomerSupport;
    }
    if (title.contains('مدیر')) return HugeIcons.strokeRoundedBriefcaseBusiness;
    if (title.contains('مالی') || title.contains('حساب')) {
      return HugeIcons.strokeRoundedCoins01;
    }
    if (title.contains('انبار')) return HugeIcons.strokeRoundedDeliveryTruck01;
    return HugeIcons.strokeRoundedBriefcase01;
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final db = context.watch<AppDatabase>();
    final provider = context.watch<BusinessSuiteProvider>();
    final now = DateTime.now();
    final employees = db.employees;

    final salesById = {
      for (final e in employees) e.id: provider.monthSalesForStaff(e.id),
    };
    final teamSales = salesById.values.fold<num>(0, (s, v) => s + v);
    final monthCommission = employees.fold<num>(
      0,
      (s, e) =>
          s +
          salesById[e.id]! *
              provider.payrollFor(e.id).commissionRatePercent /
              100,
    );
    final activeCount = employees.where((e) => e.isActive).length;
    final presentIds = provider.todayEntries.map((e) => e.employeeId).toSet();
    final presentCount = employees
        .where((e) => presentIds.contains(e.id))
        .length;
    bool onLeave(Employee e) =>
        e.employmentStatus == EmployeeStatus.onLeave ||
        provider.isOnApprovedLeave(e.id, now);

    final titles =
        employees
            .map((e) => e.title.trim())
            .where((t) => t.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final filter =
        (_filter.startsWith('title:') && !titles.contains(_filter.substring(6)))
        ? 'all'
        : _filter;

    final q = _query.trim();
    final qDigits = _digits(q);
    final visible =
        employees.where((e) {
          final matchesFilter = switch (filter) {
            'present' => presentIds.contains(e.id),
            'leave' => onLeave(e),
            _ when filter.startsWith('title:') =>
              e.title.trim() == filter.substring(6),
            _ => true,
          };
          if (!matchesFilter) return false;
          if (q.isEmpty) return true;
          return e.fullName.contains(q) ||
              e.title.contains(q) ||
              (qDigits.isNotEmpty && _digits(e.phone).contains(qDigits));
        }).toList()..sort((a, b) {
          final bySales = salesById[b.id]!.compareTo(salesById[a.id]!);
          return bySales != 0 ? bySales : a.fullName.compareTo(b.fullName);
        });
    final topSales = visible.isEmpty ? 0 : salesById[visible.first.id]!;

    return BizScaffold(
      title: 'پرسنل',
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverList.list(
              children: [
                StaggeredEntrance(
                  index: 0,
                  child: _TeamHero(
                    monthName: JalaliDate.fromDateTime(now).monthName,
                    teamSales: teamSales,
                    activeCount: activeCount,
                    presentCount: presentCount,
                    monthCommission: monthCommission,
                    employees: employees,
                    presentIds: presentIds,
                    onLeave: onLeave,
                  ),
                ),
                const SizedBox(height: 14),
                StaggeredEntrance(
                  index: 1,
                  child: AnimatedSearchBottomBorder(
                    child: TextField(
                      controller: _search,
                      onChanged: _onQueryChanged,
                      style: vazir(14, pal.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'جستجو در نام، سمت یا شماره تماس…',
                        hintStyle: vazir(13, pal.textMuted),
                        prefixIcon: HugeIcon(
                          icon: HugeIcons.strokeRoundedSearch01,
                          color: pal.textMuted,
                          size: 20,
                        ),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchDebounce?.cancel();
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                icon: HugeIcon(
                                  icon: HugeIcons.strokeRoundedCancel01,
                                  color: pal.textMuted,
                                  size: 18,
                                ),
                              ),
                        filled: true,
                        fillColor: pal.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                StaggeredEntrance(
                  index: 2,
                  child: ChipFilterRow(
                    children: [
                      BizChip(
                        label: 'همه',
                        icon: HugeIcons.strokeRoundedUserGroup,
                        color: BizColors.limeDeep,
                        selected: filter == 'all',
                        onTap: () => setState(() => _filter = 'all'),
                      ),
                      for (final title in titles)
                        BizChip(
                          label: title,
                          icon: _titleIcon(title),
                          color: BizColors.limeDeep,
                          selected: filter == 'title:$title',
                          onTap: () => setState(() => _filter = 'title:$title'),
                        ),
                      BizChip(
                        label: 'حاضر امروز',
                        icon: HugeIcons.strokeRoundedCheckmarkCircle02,
                        color: pal.success,
                        selected: filter == 'present',
                        onTap: () => setState(() => _filter = 'present'),
                      ),
                      BizChip(
                        label: 'مرخصی',
                        icon: HugeIcons.strokeRoundedBeach02,
                        color: pal.info,
                        selected: filter == 'leave',
                        onTap: () => setState(() => _filter = 'leave'),
                      ),
                    ],
                  ),
                ),
                SectionTitle(
                  'عملکرد این ماه',
                  action: Text(
                    'مرتب‌سازی: فروش',
                    style: vazir(
                      12,
                      BizColors.limeDeep,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (employees.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 124),
              sliver: SliverToBoxAdapter(
                child: BizEmptyState(
                  icon3d: 'personnel',
                  title: 'هنوز پرسنلی ثبت نشده',
                  message:
                      'اولین عضو تیم را اضافه کنید تا فروش، حضور و پورسانت او اینجا دیده شود.',
                  actionLabel: 'افزودن پرسنل',
                  onAction: () => context.push('/employees/new'),
                ),
              ),
            )
          else if (visible.isEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 124),
              sliver: SliverToBoxAdapter(
                child: BizEmptyState(
                  icon3d: 'personnel',
                  title: 'نتیجه‌ای پیدا نشد',
                  message: 'فیلتر یا عبارت جستجو را تغییر دهید.',
                  actionLabel: 'نمایش همه',
                  onAction: () {
                    _searchDebounce?.cancel();
                    _search.clear();
                    setState(() {
                      _query = '';
                      _filter = 'all';
                    });
                  },
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 124),
              sliver: SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, i) => StaggeredEntrance(
                  index: 3,
                  child: _listCardSegment(
                    index: i,
                    count: visible.length,
                    child: Column(
                      children: [
                        if (i > 0) Divider(height: 1, color: pal.border),
                        _EmployeeRow(
                          employee: visible[i],
                          sales: salesById[visible[i].id]!,
                          topSales: topSales,
                          provider: provider,
                          now: now,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// قطعهٔ کارت فهرست تنبل: همان سطح/حاشیه/گردی BizCard، ولی هر ردیف
  /// جدا ساخته می‌شود تا SliverList.builder فقط ردیف‌های دیده‌شده را بسازد.
  Widget _listCardSegment({
    required int index,
    required int count,
    required Widget child,
  }) {
    final pal = context.pal;
    final first = index == 0;
    final last = index == count - 1;
    final side = BorderSide(color: pal.border);
    return Container(
      padding: EdgeInsets.fromLTRB(16, first ? 6 : 0, 16, last ? 6 : 0),
      decoration: BoxDecoration(
        color: pal.surface,
        borderRadius: BorderRadius.vertical(
          top: first ? const Radius.circular(24) : Radius.zero,
          bottom: last ? const Radius.circular(24) : Radius.zero,
        ),
        border: Border(
          left: side,
          right: side,
          top: first ? side : BorderSide.none,
          bottom: last ? side : BorderSide.none,
        ),
      ),
      child: child,
    );
  }
}

/// هیروی مشکی فروش تیم با سه باکس شیشه‌ای.
class _TeamHero extends StatelessWidget {
  const _TeamHero({
    required this.monthName,
    required this.teamSales,
    required this.activeCount,
    required this.presentCount,
    required this.monthCommission,
    required this.employees,
    required this.presentIds,
    required this.onLeave,
  });

  final String monthName;
  final num teamSales, monthCommission;
  final int activeCount, presentCount;
  final List<Employee> employees;
  final Set<String> presentIds;
  final bool Function(Employee) onLeave;

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: pal.heroFill,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Biz3dIcon('personnel', size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'فروش تیم در $monthName‌ماه',
                      style: vazir(
                        12.5,
                        Colors.white.withValues(alpha: .7),
                        weight: FontWeight.w600,
                      ),
                    ),
                    CounterText(
                      value: teamSales,
                      money: true,
                      style: lalezar(30, BizColors.lime),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (employees.isNotEmpty) ...[
            const SizedBox(height: 16),
            _OverlappingProfiles(
              employees: employees,
              presentIds: presentIds,
              onLeave: onLeave,
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _GlassStat(
                  label: 'پرسنل فعال',
                  value: '${FaNum.ofInt(activeCount)} نفر',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassStat(
                  label: 'حاضر امروز',
                  value: '${FaNum.ofInt(presentCount)} نفر',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassStat(
                  label: 'پورسانت ماه',
                  value: Fmt.compactMoneyShort(monthCommission),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// دایره‌های پروفایل پرسنل، کنار هم و هم‌پوشان از سمت راست.
/// حداکثر پنج نفر دیده می‌شوند و بقیه با +N مشخص‌اند؛ لمس هر دایره
/// پروفایل همان شخص را باز می‌کند.
class _OverlappingProfiles extends StatelessWidget {
  const _OverlappingProfiles({
    required this.employees,
    required this.presentIds,
    required this.onLeave,
  });

  final List<Employee> employees;
  final Set<String> presentIds;
  final bool Function(Employee) onLeave;

  static const double _size = 48;
  static const double _step = 34;
  static const int _maxVisible = 5;

  Color _avatarColor(Employee employee) {
    const legacy = {0xFF642CA9, 0xFF2563EB};
    if (!legacy.contains(employee.colorValue)) {
      return Color(employee.colorValue);
    }
    const palette = [
      Color(0xFF5F7D18),
      Color(0xFF202124),
      Color(0xFF0F766E),
      Color(0xFF9A3412),
      Color(0xFF6D28D9),
      Color(0xFF155E75),
    ];
    final hash = employee.id.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
    return palette[hash % palette.length];
  }

  String _initials(Employee employee) {
    final parts = employee.fullName.trim().split(RegExp(r'\s+'))
      ..removeWhere((part) => part.isEmpty);
    if (parts.isEmpty) return '؟';
    String first(String value) => String.fromCharCode(value.runes.first);
    return parts.length == 1
        ? first(parts.first)
        : '${first(parts.first)}${first(parts.last)}';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final sorted = [...employees]
      ..sort((a, b) {
        int rank(Employee e) =>
            presentIds.contains(e.id) ? 0 : (onLeave(e) ? 1 : 2);
        final byStatus = rank(a).compareTo(rank(b));
        return byStatus != 0 ? byStatus : a.fullName.compareTo(b.fullName);
      });
    final visible = sorted.take(_maxVisible).toList();
    final overflow = sorted.length - visible.length;
    final slots = visible.length + (overflow > 0 ? 1 : 0);
    final width = _size + (slots - 1) * _step;

    Widget avatar(Employee employee, int index) {
      final present = presentIds.contains(employee.id);
      final leave = !present && onLeave(employee);
      final statusColor = present
          ? pal.success
          : leave
          ? pal.info
          : pal.textMuted;
      final statusLabel = present
          ? 'حاضر'
          : leave
          ? 'مرخصی'
          : 'غایب';
      return Positioned(
        right: index * _step,
        child: Semantics(
          button: true,
          label: '${employee.fullName}، $statusLabel',
          child: InkWell(
            onTap: () => context.push('/employees/${employee.id}'),
            customBorder: const CircleBorder(),
            child: Tooltip(
              message: '${employee.fullName} • $statusLabel',
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: _size,
                    height: _size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _avatarColor(employee),
                      shape: BoxShape.circle,
                      border: Border.all(color: BizColors.black, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: .28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: employee.avatarAsset.startsWith('assets/')
                        ? ClipOval(
                            child: Image.asset(
                              employee.avatarAsset,
                              width: _size,
                              height: _size,
                              cacheWidth: (_size * 2).round(),
                              cacheHeight: (_size * 2).round(),
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Text(
                                _initials(employee),
                                style: lalezar(15, Colors.white),
                              ),
                            ),
                          )
                        : Text(
                            _initials(employee),
                            style: lalezar(15, Colors.white),
                          ),
                  ),
                  Positioned(
                    left: 1,
                    bottom: 1,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                        border: Border.all(color: BizColors.black, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: width,
          height: _size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // نفر اول سمت راست و روی بقیه است؛ هر نفر بعدی از سمت چپ
              // زیر دایره قبلی هم‌پوشان می‌شود.
              for (var i = visible.length - 1; i >= 0; i--)
                avatar(visible[i], i),
              if (overflow > 0)
                Positioned(
                  right: visible.length * _step,
                  child: Container(
                    width: _size,
                    height: _size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .16),
                      shape: BoxShape.circle,
                      border: Border.all(color: BizColors.black, width: 2.5),
                    ),
                    child: Text(
                      '+${FaNum.ofInt(overflow)}',
                      style: vazir(13, Colors.white, weight: FontWeight.w900),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              _legend(pal.success, 'حاضر'),
              _legend(pal.info, 'مرخصی'),
              _legend(pal.textMuted, 'غایب'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legend(Color color, String label) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: vazir(11, Colors.white.withValues(alpha: .72))),
    ],
  );
}

class _GlassStat extends StatelessWidget {
  const _GlassStat({required this.label, required this.value});

  final String label, value;

  @override
  Widget build(BuildContext context) {
    return FrostedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: vazir(11.5, Colors.white.withValues(alpha: .65)),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(value, style: lalezar(19, Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _EmployeeRow extends StatelessWidget {
  const _EmployeeRow({
    required this.employee,
    required this.sales,
    required this.topSales,
    required this.provider,
    required this.now,
  });

  final Employee employee;
  final num sales, topSales;
  final BusinessSuiteProvider provider;
  final DateTime now;

  String get _initials {
    final parts = employee.fullName.trim().split(RegExp(r'\s+'))
      ..removeWhere((p) => p.isEmpty);
    if (parts.isEmpty) return '؟';
    String firstChar(String s) => String.fromCharCode(s.runes.first);
    if (parts.length == 1) return firstChar(parts.first);
    return '${firstChar(parts.first)}${firstChar(parts.last)}';
  }

  String get _subtitle {
    final payroll = provider.payrollFor(employee.id);
    final parts = <String>[
      employee.title.trim().isEmpty ? 'بدون سمت' : employee.title.trim(),
    ];
    if (payroll.baseSalary > 0) {
      parts.add('ثابت ${Fmt.compactMoneyShort(payroll.baseSalary)}');
    }
    if (payroll.commissionRatePercent > 0) {
      parts.add('پورسانت ${Fmt.percent(payroll.commissionRatePercent)}');
    } else if (payroll.serviceCommissionRates.length == 1) {
      parts.add(
        'خدمت ${Fmt.percent(payroll.serviceCommissionRates.values.first)}',
      );
    } else if (payroll.serviceCommissionRates.length > 1) {
      parts.add(
        'پورسانت ${FaNum.ofInt(payroll.serviceCommissionRates.length)} خدمت',
      );
    } else {
      parts.add('بدون پورسانت');
    }
    return parts.join(' · ');
  }

  Widget _statusChip(BuildContext context) {
    final pal = context.pal;
    final status = employee.employmentStatus;
    if (status == EmployeeStatus.inactive ||
        status == EmployeeStatus.suspended) {
      return BizChip(
        label: status.label,
        icon: HugeIcons.strokeRoundedUserRemove01,
        color: pal.danger,
      );
    }
    if (status == EmployeeStatus.onLeave ||
        provider.isOnApprovedLeave(employee.id, now)) {
      return BizChip(
        label: 'مرخصی',
        icon: HugeIcons.strokeRoundedBeach02,
        color: pal.info,
      );
    }
    final today =
        provider.todayEntries.where((e) => e.employeeId == employee.id).toList()
          ..sort((a, b) => a.checkIn.compareTo(b.checkIn));
    if (today.isEmpty) {
      return BizChip(
        label: 'غایب',
        icon: HugeIcons.strokeRoundedClock01,
        color: pal.textMuted,
      );
    }
    final late = today.first.lateMinutes;
    if (late > 0) {
      return BizChip(
        label: 'تأخیر ${FaNum.ofInt(late)} دقیقه',
        icon: HugeIcons.strokeRoundedAlarmClock,
        color: pal.warning,
      );
    }
    return BizChip(
      label: 'حاضر',
      icon: HugeIcons.strokeRoundedCheckmarkCircle02,
      color: BizColors.limeDeep,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final ratio = topSales > 0 ? (sales / topSales).clamp(0.0, 1.0) : 0.0;
    return InkWell(
      onTap: () => context.push('/employees/${employee.id}'),
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: BizColors.lime.withValues(alpha: .22),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    _initials,
                    style: lalezar(17, BizColors.limeDeep),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        employee.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(
                          15,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(12, pal.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Fmt.compactMoneyShort(sales),
                      style: vazir(
                        15,
                        pal.textPrimary,
                        weight: FontWeight.w800,
                      ),
                    ),
                    Text('فروش ماه', style: vazir(11, pal.textMuted)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: ratio.toDouble()),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => ClipRRect(
                      borderRadius: BorderRadius.circular(99),
                      child: LinearProgressIndicator(
                        value: v,
                        minHeight: 7,
                        backgroundColor: pal.surfaceAlt,
                        valueColor: const AlwaysStoppedAnimation(
                          BizColors.limeDeep,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                _statusChip(context),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
