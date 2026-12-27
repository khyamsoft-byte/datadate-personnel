import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';

import '../../app/theme/app_palette.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/jalali.dart';
import '../../core/widgets/jalali_picker.dart';
import '../../data/mock/app_database.dart';
import 'business_models.dart';
import 'business_provider.dart';
import 'invoice_form_page.dart';
import 'invoice_pdf.dart';
import 'widgets.dart';

Color projectStatusColor(BuildContext context, ProjectStatus status) {
  final pal = context.pal;
  return switch (status) {
    ProjectStatus.active => BizColors.limeDeep,
    ProjectStatus.done => pal.success,
    ProjectStatus.paused => pal.warning,
    ProjectStatus.cancelled => pal.danger,
  };
}

/// ساخت/ویرایش پروژه.
Future<BizProject?> showProjectFormDialog(
  BuildContext context, {
  BizProject? existing,
}) async {
  final provider = context.read<BusinessSuiteProvider>();
  final name = TextEditingController(text: existing?.name ?? '');
  final notes = TextEditingController(text: existing?.notes ?? '');
  var customerId = existing?.customerId;
  var status = existing?.status ?? ProjectStatus.active;
  var startAt = existing?.startAt ?? DateTime.now();
  var endAt = existing?.endAt;
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(
          existing == null ? 'پروژه جدید' : 'ویرایش پروژه',
          style: lalezar(18, ctx.pal.textPrimary),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BizTextField(controller: name, label: 'نام پروژه *'),
              DropdownButtonFormField<String?>(
                initialValue: customerId,
                decoration: InputDecoration(
                  labelText: 'مشتری',
                  labelStyle: vazir(13, ctx.pal.textSecondary),
                  filled: true,
                  fillColor: ctx.pal.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                style: vazir(14, ctx.pal.textPrimary),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('بدون مشتری'),
                  ),
                  for (final c in provider.customers)
                    DropdownMenuItem(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) => setLocal(() => customerId = v),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final s in ProjectStatus.values)
                    BizChip(
                      label: s.label,
                      color: projectStatusColor(ctx, s),
                      selected: status == s,
                      onTap: () => setLocal(() => status = s),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              BizButton(
                label: 'شروع: ${JalaliDate.fromDateTime(startAt).long}',
                icon: HugeIcons.strokeRoundedCalendar03,
                dark: true,
                expand: true,
                onPressed: () async {
                  final picked = await showJalaliDatePicker(
                    ctx,
                    initial: JalaliDate.fromDateTime(startAt),
                    title: 'تاریخ شروع پروژه',
                  );
                  if (picked != null) {
                    setLocal(() => startAt = picked.toDateTime());
                  }
                },
              ),
              const SizedBox(height: 8),
              BizButton(
                label: endAt == null
                    ? 'تاریخ پایان (اختیاری)'
                    : 'پایان: ${JalaliDate.fromDateTime(endAt!).long}',
                icon: HugeIcons.strokeRoundedCalendar03,
                expand: true,
                onPressed: () async {
                  final picked = await showJalaliDatePicker(
                    ctx,
                    initial: JalaliDate.fromDateTime(
                      endAt ?? startAt.add(const Duration(days: 30)),
                    ),
                    title: 'تاریخ پایان پروژه',
                  );
                  if (picked != null) {
                    setLocal(() => endAt = picked.toDateTime());
                  }
                },
              ),
              const SizedBox(height: 12),
              BizTextField(controller: notes, label: 'یادداشت', maxLines: 2),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(label: 'ذخیره', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    ),
  );
  if (ok != true || !context.mounted) return null;
  if (name.text.trim().isEmpty) {
    showBizSnack(context, 'نام پروژه الزامی است.', error: true);
    return null;
  }
  if (endAt != null && endAt!.isBefore(startAt)) {
    showBizSnack(
      context,
      'تاریخ پایان نمی‌تواند قبل از شروع باشد.',
      error: true,
    );
    return null;
  }
  final customer = provider.customerById(customerId);
  final project = BizProject(
    id: existing?.id ?? BusinessSuiteProvider.newId(),
    name: name.text.trim(),
    customerId: customerId,
    customerName: customer?.name ?? existing?.customerName ?? '',
    status: status,
    startAt: startAt,
    endAt: endAt,
    materials: existing?.materials ?? const [],
    staffCosts: existing?.staffCosts ?? const [],
    expenses: existing?.expenses ?? const [],
    notes: notes.text.trim(),
    createdAt: existing?.createdAt,
  );
  await provider.updateProject(project);
  if (context.mounted) showBizSnack(context, 'پروژه ذخیره شد.');
  return project;
}

/// لیست پروژه‌ها با سود و حاشیه سود.
class ProjectsPage extends StatefulWidget {
  const ProjectsPage({super.key, this.autoAdd = false});
  final bool autoAdd;

  @override
  State<ProjectsPage> createState() => _ProjectsPageState();
}

/// فیلترهای صفحه پروژه‌ها مطابق کانسپت مرحله ۵.
enum _ProjectFilter {
  all('همه', HugeIcons.strokeRoundedBriefcase01),
  active('در حال اجرا', HugeIcons.strokeRoundedChartLineData01),
  done('تمام‌شده', HugeIcons.strokeRoundedCheckmarkCircle02),
  topProfit('سودآورترین', HugeIcons.strokeRoundedBarChart);

  const _ProjectFilter(this.label, this.icon);
  final String label;
  final List<List<dynamic>> icon;
}

class _ProjectsPageState extends State<ProjectsPage> {
  @override
  void initState() {
    super.initState();
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final p = await showProjectFormDialog(context);
        if (p != null && mounted) context.push('/projects/${p.id}');
      });
    }
  }

  String _query = '';
  _ProjectFilter _filter = _ProjectFilter.all;

  bool _matches(ProjectFinance f) {
    final byFilter = switch (_filter) {
      _ProjectFilter.all => true,
      _ProjectFilter.active => f.project.status == ProjectStatus.active,
      _ProjectFilter.done => f.project.status == ProjectStatus.done,
      _ProjectFilter.topProfit => true,
    };
    return byFilter &&
        (_query.isEmpty ||
            f.project.name.contains(_query) ||
            f.project.customerName.contains(_query));
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    // رتبه‌بندی سود: سودآورترین اول (ترتیب پروایدر)؛ در فیلتر سودآورترین
    // همین رتبه با شماره روی کارت‌ها نمایش داده می‌شود.
    final ranking = provider.projectProfitRanking.where(_matches).toList();

    return BizScaffold(
      title: 'پروژه‌ها',
      actions: [
        _addPill('پروژه جدید', () async {
          final project = await showProjectFormDialog(context);
          if (project != null && context.mounted) {
            context.push('/projects/${project.id}');
          }
        }),
        IconButton(
          tooltip: 'خروجی CSV گزارش پروژه‌ها',
          onPressed: provider.projects.isEmpty
              ? null
              : () => shareTextFile(
                  'projects-report.csv',
                  provider.csvProjectsReport(),
                  subject: 'گزارش سود پروژه‌ها',
                ),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDownload04,
            color: provider.projects.isEmpty ? pal.textMuted : pal.textPrimary,
            size: 22,
          ),
        ),
      ],
      body: !provider.loaded
          ? const BizSkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              children: [
                BizHero(
                  title: 'سود خالص پروژه‌ها',
                  subtitle:
                      '${FaNum.ofInt(provider.projects.length)} پروژه · '
                      '${FaNum.ofInt(provider.activeProjectsCount)} در حال اجرا',
                  trailing: const Biz3dIcon('dashboard', size: 76),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CounterText(
                        value: provider.totalProjectsProfit,
                        money: true,
                        style: lalezar(
                          28,
                          provider.totalProjectsProfit >= 0
                              ? BizColors.lime
                              : const Color(0xFFFF9D9D),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _heroGlassBox(
                            'درآمد پروژه‌ها',
                            provider.totalProjectsIncome,
                            HugeIcons.strokeRoundedMoneyReceive01,
                          ),
                          const SizedBox(width: 9),
                          _heroGlassBox(
                            'مواد اولیه',
                            provider.totalProjectsMaterialsCost,
                            HugeIcons.strokeRoundedPackage,
                          ),
                          const SizedBox(width: 9),
                          _heroGlassBox(
                            'هزینه پرسنل',
                            provider.totalProjectsPersonnelCost,
                            HugeIcons.strokeRoundedUserGroup,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v.trim()),
                  style: vazir(14, pal.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو: نام پروژه یا مشتری',
                    hintStyle: vazir(13, pal.textMuted),
                    prefixIcon: HugeIcon(
                      icon: HugeIcons.strokeRoundedSearch01,
                      color: pal.textMuted,
                      size: 20,
                    ),
                    filled: true,
                    fillColor: pal.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: pal.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: pal.border),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    children: [
                      for (final f in _ProjectFilter.values) ...[
                        BizChip(
                          label: f.label,
                          icon: f.icon,
                          color: BizColors.limeDeep,
                          selected: _filter == f,
                          onTap: () => setState(() => _filter = f),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                SectionTitle(
                  _filter == _ProjectFilter.topProfit
                      ? 'رتبه‌بندی سود پروژه‌ها'
                      : 'پروژه‌ها',
                  action: Text(
                    'رتبه‌بندی سود',
                    style: vazir(
                      12,
                      BizColors.limeDeep,
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
                if (ranking.isEmpty)
                  BizEmptyState(
                    icon3d: 'dashboard',
                    title: provider.projects.isEmpty
                        ? 'هنوز پروژه‌ای ثبت نشده'
                        : 'پروژه‌ای پیدا نشد',
                    message: provider.projects.isEmpty
                        ? 'پروژه بسازید، مواد و هزینه پرسنل را ثبت کنید و سود را زنده ببینید.'
                        : 'فیلتر یا جستجو را تغییر دهید.',
                    actionLabel: provider.projects.isEmpty
                        ? 'ساخت پروژه'
                        : null,
                    onAction: provider.projects.isEmpty
                        ? () => showProjectFormDialog(context)
                        : null,
                  )
                else
                  for (var i = 0; i < ranking.length; i++) ...[
                    StaggeredEntrance(
                      index: i,
                      child: _projectCard(
                        ranking[i],
                        rank: _filter == _ProjectFilter.topProfit
                            ? i + 1
                            : null,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
    );
  }

  /// قرص لایم افزودن در هدر (مطابق کانسپت؛ دکمه + وسط هم همین فرم را باز می‌کند).
  Widget _addPill(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD2F47E), Color(0xFF9DBE3F)],
            ),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const HugeIcon(
                icon: HugeIcons.strokeRoundedAdd01,
                color: BizColors.onLime,
                size: 15,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: vazir(12, BizColors.onLime, weight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// باکس گلس داخل هیروی مشکی (درآمد/مواد/پرسنل).
  Widget _heroGlassBox(String label, num value, List<List<dynamic>> icon) {
    return Expanded(
      child: GlassPanel(
        dark: true,
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                HugeIcon(icon: icon, color: BizColors.lime, size: 15),
                const SizedBox(width: 5),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: vazir(10.5, Colors.white.withValues(alpha: .65)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                Fmt.compactMoney(value),
                maxLines: 1,
                style: vazir(14.5, Colors.white, weight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _projectCard(ProjectFinance f, {int? rank}) {
    final pal = context.pal;
    final project = f.project;
    final profitable = f.profit >= 0;
    final marginColor = f.income <= 0
        ? pal.textSecondary
        : f.marginPercent >= 40
        ? BizColors.limeDeep
        : f.marginPercent >= 15
        ? const Color(0xFFD98E1B)
        : pal.danger;
    return PressableScale(
      onTap: () => context.push('/projects/${project.id}'),
      child: BizCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: BizColors.black,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  alignment: Alignment.center,
                  child: const HugeIcon(
                    icon: HugeIcons.strokeRoundedBriefcase01,
                    color: BizColors.lime,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(
                          15,
                          pal.textPrimary,
                          weight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        [
                          if (project.customerName.isNotEmpty)
                            'مشتری: ${project.customerName}',
                          'شروع ${JalaliDate.fromDateTime(project.startAt).short}',
                          if (project.endAt != null)
                            'پایان ${JalaliDate.fromDateTime(project.endAt!).short}',
                          project.status.label,
                        ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: vazir(11.5, pal.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (rank != null)
                      BizChip(
                        label: 'رتبه ${FaNum.ofInt(rank)}',
                        icon: HugeIcons.strokeRoundedBarChart,
                        color: BizColors.limeDeep,
                        selected: true,
                      )
                    else
                      BizChip(
                        label:
                            'حاشیه سود ${FaNum.convert(f.marginPercent.toStringAsFixed(1).replaceAll('.', '٫'))}٪',
                        color: marginColor,
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            _breakdownBar(f),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _miniStat('درآمد', f.income, pal.textSecondary),
                _miniStat('مواد', project.materialsCost, _materialsColor),
                _miniStat('پرسنل', project.personnelCost, _personnelColor),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Fmt.compactMoney(f.profit),
                      style: vazir(
                        13,
                        profitable ? BizColors.limeDeep : pal.danger,
                        weight: FontWeight.w900,
                      ),
                    ),
                    Text('سود', style: vazir(10.5, pal.textMuted)),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _materialsColor = Color(0xFFE8A33D);
  static const _personnelColor = Color(0xFF5B8DEF);

  /// نوار ترکیب: مواد (نارنجی) / پرسنل (آبی) / سود (لایم) نسبت به درآمد؛
  /// بدون درآمد، ترکیب هزینه‌ها نسبت به جمع هزینه نشان داده می‌شود.
  Widget _breakdownBar(ProjectFinance f) {
    final project = f.project;
    final base = f.income > 0
        ? f.income.toDouble()
        : (project.totalCost > 0 ? project.totalCost.toDouble() : 1.0);
    double frac(num v) => (v / base).clamp(0, 1).toDouble();
    final segments = <(double, Color)>[
      (frac(project.materialsCost), _materialsColor),
      (frac(project.personnelCost), _personnelColor),
      if (f.income > 0 && f.profit > 0) (frac(f.profit), BizColors.lime),
      if (f.income <= 0 && project.otherCost > 0)
        (frac(project.otherCost), context.pal.textMuted),
    ].where((s) => s.$1 > 0).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: Container(
        height: 9,
        color: context.pal.border.withValues(alpha: .55),
        child: Row(
          children: [
            for (final (value, color) in segments)
              Expanded(
                flex: (value * 1000).round().clamp(1, 1000),
                child: Container(color: color),
              ),
            if (segments.fold<double>(0, (s, e) => s + e.$1) < 0.999)
              Expanded(
                flex:
                    ((1 - segments.fold<double>(0, (s, e) => s + e.$1)) * 1000)
                        .round()
                        .clamp(1, 1000),
                child: const SizedBox.shrink(),
              ),
          ],
        ),
      ),
    );
  }

  Widget _miniStat(String label, num value, Color dot) {
    final pal = context.pal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Fmt.compactMoneyShort(value),
          style: vazir(12.5, pal.textPrimary, weight: FontWeight.w800),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(label, style: vazir(10.5, pal.textMuted)),
          ],
        ),
      ],
    );
  }
}

/// جزئیات پروژه: مواد، پرسنل، هزینه‌ها، فاکتورها، نمودار و گزارش.
class ProjectDetailPage extends StatelessWidget {
  const ProjectDetailPage({super.key, required this.projectId});

  final String projectId;

  Future<void> _addMaterial(BuildContext context, BizProject project) async {
    final name = TextEditingController();
    final qty = TextEditingController(text: '1');
    var unit = context.read<BusinessSuiteProvider>().defaultUnit;
    final cost = TextEditingController(text: '0');
    final supplier = TextEditingController();
    final waste = TextEditingController(text: '0');
    String? inventoryItemId;
    final provider = context.read<BusinessSuiteProvider>();
    final inventory = provider.activeInventory;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'مواد اولیه جدید',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BizTextField(controller: name, label: 'نام ماده *'),
                if (inventory.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String?>(
                      initialValue: inventoryItemId,
                      decoration: InputDecoration(
                        labelText: 'کالای انبار مرتبط (کسر خودکار)',
                        labelStyle: vazir(13, ctx.pal.textSecondary),
                        filled: true,
                        fillColor: ctx.pal.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      style: vazir(13.5, ctx.pal.textPrimary),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('بدون ارتباط با انبار'),
                        ),
                        for (final stock in inventory)
                          DropdownMenuItem<String?>(
                            value: stock.id,
                            child: Text(stock.name),
                          ),
                      ],
                      onChanged: (v) => setLocal(() {
                        inventoryItemId = v;
                        final stock = provider.inventoryById(v);
                        if (stock != null) {
                          if (name.text.trim().isEmpty) name.text = stock.name;
                          unit = stock.unit;
                          if (parseAmount(cost.text) == 0) {
                            cost.text = amountText(stock.purchasePrice);
                          }
                        }
                      }),
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: BizTextField(
                        controller: qty,
                        label: 'مقدار',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: UnitDropdown(
                        label: 'واحد',
                        value: unit,
                        units: provider.units,
                        onChanged: (v) => setLocal(() => unit = v),
                      ),
                    ),
                  ],
                ),
                BizTextField(
                  controller: cost,
                  label: 'هزینه واحد',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                ),
                BizTextField(controller: supplier, label: 'تأمین‌کننده'),
                BizTextField(
                  controller: waste,
                  label: 'ضایعات',
                  suffix: '٪',
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(label: 'ثبت', onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    if (name.text.trim().isEmpty || parseAmount(qty.text) <= 0) {
      showBizSnack(context, 'نام ماده و مقدار معتبر وارد کنید.', error: true);
      return;
    }
    if (parseAmount(cost.text) < 0) {
      showBizSnack(context, 'هزینه واحد نمی‌تواند منفی باشد.', error: true);
      return;
    }
    final wasteValue = parseAmount(waste.text);
    if (wasteValue < 0 || wasteValue > 100) {
      showBizSnack(
        context,
        'درصد ضایعات باید بین صفر تا صد باشد.',
        error: true,
      );
      return;
    }
    await context.read<BusinessSuiteProvider>().updateProject(
      project.copyWith(
        materials: [
          ...project.materials,
          ProjectMaterial(
            id: BusinessSuiteProvider.newId(),
            name: name.text.trim(),
            qty: parseAmount(qty.text).toDouble(),
            unit: unit,
            unitCost: parseAmount(cost.text),
            supplier: supplier.text.trim(),
            wastePercent: wasteValue,
            inventoryItemId: inventoryItemId,
          ),
        ],
      ),
    );
  }

  Future<void> _addStaffCost(BuildContext context, BizProject project) async {
    final db = context.read<AppDatabase>();
    final employees = db.employees.where((e) => e.isActive).toList();
    if (employees.isEmpty) {
      showBizSnack(context, 'پرسنلی برای تخصیص وجود ندارد.', error: true);
      return;
    }
    var employee = employees.first;
    final hours = TextEditingController(text: '0');
    final days = TextEditingController(text: '0');
    final rate = TextEditingController(text: '0');
    final salaryShare = TextEditingController(text: '0');
    final commission = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text(
            'هزینه پرسنل پروژه',
            style: lalezar(18, ctx.pal.textPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in employees)
                      BizChip(
                        label: e.fullName,
                        color: BizColors.limeDeep,
                        selected: employee.id == e.id,
                        onTap: () => setLocal(() => employee = e),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: BizTextField(
                        controller: hours,
                        label: 'ساعت کار',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: BizTextField(
                        controller: days,
                        label: 'یا روز کار',
                        keyboardType: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                BizTextField(
                  controller: rate,
                  label: 'نرخ هر ساعت/روز',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                ),
                BizTextField(
                  controller: salaryShare,
                  label: 'سهم از حقوق ثابت',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                ),
                BizTextField(
                  controller: commission,
                  label: 'پورسانت پروژه',
                  suffix: 'تومان',
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
            ),
            BizButton(label: 'ثبت', onPressed: () => Navigator.pop(ctx, true)),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    final staffCost = ProjectStaffCost(
      id: BusinessSuiteProvider.newId(),
      staffId: employee.id,
      staffName: employee.fullName,
      hours: parseAmount(hours.text).toDouble(),
      days: parseAmount(days.text).toDouble(),
      rate: parseAmount(rate.text),
      salaryShare: parseAmount(salaryShare.text),
      commission: parseAmount(commission.text),
    );
    if (staffCost.hours < 0 ||
        staffCost.days < 0 ||
        staffCost.rate < 0 ||
        staffCost.salaryShare < 0 ||
        staffCost.commission < 0) {
      showBizSnack(
        context,
        'مقادیر هزینه پرسنل نمی‌توانند منفی باشند.',
        error: true,
      );
      return;
    }
    if (staffCost.totalCost <= 0) {
      showBizSnack(
        context,
        'ساعت/روز کار و نرخ، سهم حقوق یا پورسانت را وارد کنید.',
        error: true,
      );
      return;
    }
    await context.read<BusinessSuiteProvider>().updateProject(
      project.copyWith(staffCosts: [...project.staffCosts, staffCost]),
    );
  }

  Future<void> _addExpense(BuildContext context, BizProject project) async {
    final title = TextEditingController();
    final amount = TextEditingController(text: '0');
    final note = TextEditingController();
    final ok = await _dialog(context, 'هزینه دیگر', [
      BizTextField(controller: title, label: 'عنوان هزینه *'),
      BizTextField(
        controller: amount,
        label: 'مبلغ',
        suffix: 'تومان',
        keyboardType: TextInputType.number,
      ),
      BizTextField(controller: note, label: 'توضیح'),
    ]);
    if (ok != true || !context.mounted) return;
    if (title.text.trim().isEmpty || parseAmount(amount.text) <= 0) {
      showBizSnack(context, 'عنوان و مبلغ معتبر وارد کنید.', error: true);
      return;
    }
    await context.read<BusinessSuiteProvider>().updateProject(
      project.copyWith(
        expenses: [
          ...project.expenses,
          ProjectExpense(
            id: BusinessSuiteProvider.newId(),
            title: title.text.trim(),
            amount: parseAmount(amount.text),
            note: note.text.trim(),
          ),
        ],
      ),
    );
  }

  Future<bool?> _dialog(
    BuildContext context,
    String title,
    List<Widget> fields,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: lalezar(18, ctx.pal.textPrimary)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: fields),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('لغو', style: vazir(13, ctx.pal.textSecondary)),
          ),
          BizButton(label: 'ثبت', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pal;
    final provider = context.watch<BusinessSuiteProvider>();
    final project = provider.projectById(projectId);

    if (!provider.loaded) {
      return const BizScaffold(title: 'پروژه', body: BizSkeletonList(count: 3));
    }
    if (project == null) {
      return BizScaffold(
        title: 'پروژه',
        body: BizEmptyState(
          icon3d: 'dashboard',
          title: 'پروژه پیدا نشد',
          message: 'این پروژه حذف شده یا شناسه‌اش معتبر نیست.',
          actionLabel: 'بازگشت به پروژه‌ها',
          onAction: () => context.go('/projects'),
        ),
      );
    }

    final f = provider.projectFinance(project);
    final linkedInvoices = provider.invoicesForProject(project.id);
    final profitable = f.profit >= 0;

    return BizScaffold(
      title: project.name,
      actions: [
        IconButton(
          tooltip: 'ویرایش پروژه',
          onPressed: () => showProjectFormDialog(context, existing: project),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedFileEdit,
            color: pal.textPrimary,
            size: 22,
          ),
        ),
        IconButton(
          tooltip: 'حذف پروژه',
          onPressed: () async {
            await provider.deleteProject(project.id);
            if (context.mounted) context.go('/projects');
          },
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedDelete02,
            color: pal.danger,
            size: 22,
          ),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          BizHero(
            title: project.name,
            subtitle: [
              if (project.customerName.isNotEmpty) project.customerName,
              project.status.label,
              'از ${JalaliDate.fromDateTime(project.startAt).long}',
              if (project.endAt != null)
                'تا ${JalaliDate.fromDateTime(project.endAt!).long}',
            ].join(' | '),
            trailing: const Biz3dIcon('dashboard', size: 80),
            child: Row(
              children: [
                _heroStat('درآمد', f.income),
                _heroStat('هزینه کل', project.totalCost),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'سود | حاشیه ${Fmt.percent(f.marginPercent)}',
                        style: vazir(11.5, Colors.white.withValues(alpha: .6)),
                      ),
                      CounterText(
                        value: f.profit,
                        money: true,
                        style: lalezar(
                          17,
                          profitable ? BizColors.lime : const Color(0xFFFF9D9D),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SectionTitle('ترکیب هزینه‌ها'),
          BizCard(
            child: project.totalCost <= 0
                ? const BizEmptyState(
                    icon3d: 'reports',
                    title: 'هزینه‌ای ثبت نشده',
                    message:
                        'مواد، پرسنل یا هزینه دیگر اضافه کنید تا نمودار ساخته شود.',
                  )
                : Row(
                    children: [
                      SizedBox(
                        width: 150,
                        height: 150,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 3,
                            centerSpaceRadius: 38,
                            sections: [
                              if (project.materialsCost > 0)
                                PieChartSectionData(
                                  value: project.materialsCost.toDouble(),
                                  color: BizColors.lime,
                                  title: 'مواد',
                                  radius: 34,
                                  titleStyle: vazir(
                                    11,
                                    BizColors.onLime,
                                    weight: FontWeight.w900,
                                  ),
                                ),
                              if (project.personnelCost > 0)
                                PieChartSectionData(
                                  value: project.personnelCost.toDouble(),
                                  color: BizColors.black,
                                  title: 'پرسنل',
                                  radius: 34,
                                  titleStyle: vazir(
                                    11,
                                    Colors.white,
                                    weight: FontWeight.w900,
                                  ),
                                ),
                              if (project.otherCost > 0)
                                PieChartSectionData(
                                  value: project.otherCost.toDouble(),
                                  color: pal.warning,
                                  title: 'دیگر',
                                  radius: 34,
                                  titleStyle: vazir(
                                    11,
                                    Colors.white,
                                    weight: FontWeight.w900,
                                  ),
                                ),
                            ],
                          ),
                          duration: const Duration(milliseconds: 650),
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          children: [
                            _costLine(
                              context,
                              'مواد اولیه',
                              project.materialsCost,
                              BizColors.limeDeep,
                            ),
                            _costLine(
                              context,
                              'هزینه پرسنل',
                              project.personnelCost,
                              pal.textPrimary,
                            ),
                            _costLine(
                              context,
                              'هزینه‌های دیگر',
                              project.otherCost,
                              pal.warning,
                            ),
                            const Divider(height: 16),
                            _costLine(
                              context,
                              'جمع هزینه',
                              project.totalCost,
                              pal.textPrimary,
                            ),
                            _costLine(
                              context,
                              'درآمد فاکتورها',
                              f.income,
                              BizColors.limeDeep,
                            ),
                            _costLine(
                              context,
                              'دریافت‌شده',
                              f.collected,
                              pal.success,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          SectionTitle(
            'مواد اولیه',
            action: BizButton(
              label: 'افزودن ماده',
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () => _addMaterial(context, project),
            ),
          ),
          if (project.materials.isEmpty)
            const BizEmptyState(
              icon3d: 'dashboard',
              title: 'ماده‌ای ثبت نشده',
              message: 'مواد مصرفی پروژه را با مقدار، هزینه و ضایعات ثبت کنید.',
            )
          else
            for (var i = 0; i < project.materials.length; i++)
              StaggeredEntrance(
                index: i,
                child: _rowCard(
                  context,
                  title: project.materials[i].name,
                  subtitle:
                      '${FaNum.convert(amountText(project.materials[i].qty))} ${project.materials[i].unit} × ${Fmt.money(project.materials[i].unitCost)}'
                      '${project.materials[i].wastePercent > 0 ? ' | ضایعات ${Fmt.percent(project.materials[i].wastePercent)}' : ''}'
                      '${project.materials[i].supplier.isEmpty ? '' : ' | ${project.materials[i].supplier}'}',
                  amount: project.materials[i].totalCost,
                  onDelete: () => provider.updateProject(
                    project.copyWith(
                      materials: [...project.materials]..removeAt(i),
                    ),
                  ),
                ),
              ),
          SectionTitle(
            'هزینه پرسنل',
            action: BizButton(
              label: 'تخصیص پرسنل',
              icon: HugeIcons.strokeRoundedUserAdd01,
              onPressed: () => _addStaffCost(context, project),
            ),
          ),
          if (project.staffCosts.isEmpty)
            const BizEmptyState(
              icon3d: 'personnel',
              title: 'پرسنلی به پروژه تخصیص نیافته',
              message: 'ساعت/روز کار، نرخ، سهم حقوق یا پورسانت را ثبت کنید.',
            )
          else
            for (var i = 0; i < project.staffCosts.length; i++)
              StaggeredEntrance(
                index: i,
                child: _rowCard(
                  context,
                  title: project.staffCosts[i].staffName,
                  subtitle:
                      'ساعت ${FaNum.convert(amountText(project.staffCosts[i].hours))} | روز ${FaNum.convert(amountText(project.staffCosts[i].days))} | نرخ ${Fmt.money(project.staffCosts[i].rate)}'
                      '${project.staffCosts[i].salaryShare > 0 ? ' | سهم حقوق ${Fmt.money(project.staffCosts[i].salaryShare)}' : ''}'
                      '${project.staffCosts[i].commission > 0 ? ' | پورسانت ${Fmt.money(project.staffCosts[i].commission)}' : ''}',
                  amount: project.staffCosts[i].totalCost,
                  onDelete: () => provider.updateProject(
                    project.copyWith(
                      staffCosts: [...project.staffCosts]..removeAt(i),
                    ),
                  ),
                ),
              ),
          SectionTitle(
            'هزینه‌های دیگر',
            action: BizButton(
              label: 'افزودن هزینه',
              icon: HugeIcons.strokeRoundedAdd01,
              onPressed: () => _addExpense(context, project),
            ),
          ),
          if (project.expenses.isEmpty)
            const BizEmptyState(
              icon3d: 'payroll',
              title: 'هزینه دیگری ثبت نشده',
              message:
                  'اجاره، حمل‌ونقل و سایر هزینه‌های پروژه را اینجا بیاورید.',
            )
          else
            for (var i = 0; i < project.expenses.length; i++)
              StaggeredEntrance(
                index: i,
                child: _rowCard(
                  context,
                  title: project.expenses[i].title,
                  subtitle: project.expenses[i].note,
                  amount: project.expenses[i].amount,
                  onDelete: () => provider.updateProject(
                    project.copyWith(
                      expenses: [...project.expenses]..removeAt(i),
                    ),
                  ),
                ),
              ),
          SectionTitle(
            'فاکتورها و درآمد پروژه',
            action: BizButton(
              label: 'فاکتور جدید',
              icon: HugeIcons.strokeRoundedInvoice,
              dark: true,
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) =>
                      InvoiceFormPage(initialCustomerId: project.customerId),
                ),
              ),
            ),
          ),
          if (linkedInvoices.isEmpty)
            const BizEmptyState(
              icon3d: 'invoice',
              title: 'فاکتوری به پروژه وصل نیست',
              message:
                  'در فرم فاکتور، این پروژه را انتخاب کنید تا درآمدش اینجا حساب شود.',
            )
          else
            for (final inv in linkedInvoices)
              _rowCard(
                context,
                title:
                    'فاکتور ${FaNum.convert(inv.number)} — ${inv.customerName}',
                subtitle:
                    '${JalaliDate.fromDateTime(inv.issuedAt).numeric} | ${inv.effectiveStatus.label}',
                amount: inv.grandTotal,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => InvoiceFormPage(invoiceId: inv.id),
                  ),
                ),
              ),
          const SectionTitle('گزارش پروژه'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              BizButton(
                label: 'خروجی اکسل (CSV)',
                icon: HugeIcons.strokeRoundedDownload04,
                onPressed: () => shareTextFile(
                  'project-${project.id}.csv',
                  provider.csvProject(project),
                  subject: 'گزارش پروژه ${project.name}',
                ),
              ),
              BizButton(
                label: 'گزارش PDF',
                icon: HugeIcons.strokeRoundedPdf01,
                dark: true,
                onPressed: () async {
                  final bytes = await buildProjectReportPdf(
                    project: project,
                    finance: f,
                    invoices: linkedInvoices,
                    businessName: provider.profile.name,
                  );
                  await sharePdfBytes(
                    'project-report.pdf',
                    bytes,
                    'گزارش پروژه ${project.name}',
                  );
                },
              ),
            ],
          ),
          if (project.notes.isNotEmpty) ...[
            const SectionTitle('یادداشت'),
            BizCard(
              child: Text(project.notes, style: vazir(13, pal.textPrimary)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _heroStat(String label, num value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: vazir(11.5, Colors.white.withValues(alpha: .6))),
        CounterText(
          value: value,
          money: true,
          style: lalezar(16, BizColors.lime),
        ),
      ],
    ),
  );

  Widget _costLine(BuildContext context, String label, num value, Color color) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 7),
              Text(label, style: vazir(12.5, pal.textPrimary)),
            ],
          ),
          Text(
            Fmt.money(value),
            style: vazir(12.5, pal.textPrimary, weight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  Widget _rowCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required num amount,
    VoidCallback? onDelete,
    VoidCallback? onTap,
  }) {
    final pal = context.pal;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: BizCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: vazir(
                      13.5,
                      pal.textPrimary,
                      weight: FontWeight.w800,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(subtitle, style: vazir(12, pal.textSecondary)),
                ],
              ),
            ),
            Text(
              Fmt.money(amount),
              style: vazir(13, pal.textPrimary, weight: FontWeight.w900),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: 'حذف',
                onPressed: onDelete,
                icon: HugeIcon(
                  icon: HugeIcons.strokeRoundedDelete02,
                  color: pal.danger,
                  size: 18,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
