import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/jalali.dart';

import '../../core/motion/app_motion.dart';
import '../../core/utils/fa_num.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_page.dart';
import '../../data/mock/app_database.dart';
import 'business_provider.dart';

enum LeaveType {
  annual('استحقاقی'),
  sick('استعلاجی'),
  unpaid('بدون حقوق'),
  hourly('ساعتی');

  const LeaveType(this.label);
  final String label;
}

class LeaveEntry {
  LeaveEntry({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.type,
    required this.from,
    required this.to,
    this.hours = 0,
    this.note = '',
    this.status = 'pending',
    this.overtimeCompHours = 0,
  });
  final String id, employeeId, employeeName, note, status;
  final LeaveType type;
  final DateTime from, to;
  final double hours, overtimeCompHours;

  double get days => type == LeaveType.hourly
      ? hours / 8
      : to.difference(from).inDays + 1;

  LeaveEntry copyWith({String? status}) => LeaveEntry(
        id: id, employeeId: employeeId, employeeName: employeeName,
        type: type, from: from, to: to, hours: hours, note: note,
        status: status ?? this.status, overtimeCompHours: overtimeCompHours,
      );

  Map<String, dynamic> toJson() => {
        'id': id, 'employeeId': employeeId, 'employeeName': employeeName,
        'type': type.name, 'from': from.toIso8601String(),
        'to': to.toIso8601String(), 'hours': hours, 'note': note,
        'status': status, 'overtimeCompHours': overtimeCompHours,
      };

  factory LeaveEntry.fromJson(Map<String, dynamic> j) => LeaveEntry(
        id: j['id'] as String? ?? '',
        employeeId: j['employeeId'] as String? ?? '',
        employeeName: j['employeeName'] as String? ?? '',
        type: LeaveType.values.firstWhere((t) => t.name == j['type'],
            orElse: () => LeaveType.annual),
        from: DateTime.tryParse(j['from'] as String? ?? '') ?? DateTime.now(),
        to: DateTime.tryParse(j['to'] as String? ?? '') ?? DateTime.now(),
        hours: (j['hours'] as num?)?.toDouble() ?? 0,
        note: j['note'] as String? ?? '',
        status: j['status'] as String? ?? 'pending',
        overtimeCompHours: (j['overtimeCompHours'] as num?)?.toDouble() ?? 0,
      );
}

String _jalali(DateTime d) {
  final j = JalaliDate.fromDateTime(d);
  return FaNum.convert('${j.year}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}');
}

/// ماژول کامل مرخصی: ثبت ساعتی/روزانه، تأیید مدیر، مانده، تقویم و اثر حقوقی.
class LeavePage extends StatefulWidget {
  const LeavePage({super.key});
  @override
  State<LeavePage> createState() => _LeavePageState();
}

class _LeavePageState extends State<LeavePage> {
  List<LeaveEntry> _items = [];
  Map<String, double> _quota = {};
  bool _loading = true;
  String _filter = 'all';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('biz_leaves');
    final quotaRaw = p.getString('biz_leave_quota');
    setState(() {
      _items = raw == null
          ? []
          : (jsonDecode(raw) as List)
              .map((e) => LeaveEntry.fromJson(e as Map<String, dynamic>))
              .toList();
      _quota = quotaRaw == null
          ? {}
          : (jsonDecode(quotaRaw) as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, (v as num).toDouble()));
      _loading = false;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
        'biz_leaves', jsonEncode(_items.map((e) => e.toJson()).toList()));
    await p.setString('biz_leave_quota', jsonEncode(_quota));
  }

  double _usedDays(String employeeId) => _items
      .where((e) => e.employeeId == employeeId && e.status == 'approved')
      .fold(0, (s, e) => s + e.days);

  double _unpaidDeduction(LeaveEntry e) {
    if (e.type != LeaveType.unpaid || e.status != 'approved') return 0;
    final salary =
        context.read<BusinessSuiteProvider>().payrollFor(e.employeeId).baseSalary;
    return salary / 30 * e.days;
  }

  Future<void> _add() async {
    final employees = context.read<AppDatabase>().employees;
    String? employeeId = employees.isEmpty ? null : employees.first.id;
    var employeeName = employees.isEmpty ? '' : employees.first.fullName;
    var type = LeaveType.annual;
    var from = DateTime.now();
    var to = DateTime.now();
    final hoursCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('ثبت مرخصی', style: TextStyle(fontFamily: 'Lalezar')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (employees.isEmpty)
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'نام پرسنل'),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'نام پرسنل الزامی است' : null,
                  )
                else
                  DropdownButtonFormField<String>(
                    value: employeeId,
                    decoration: const InputDecoration(labelText: 'پرسنل'),
                    items: employees
                        .map((e) => DropdownMenuItem(
                            value: e.id, child: Text(e.fullName)))
                        .toList(),
                    onChanged: (v) => setLocal(() {
                      employeeId = v;
                      employeeName =
                          employees.firstWhere((e) => e.id == v).fullName;
                    }),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<LeaveType>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'نوع مرخصی'),
                  items: LeaveType.values
                      .map((t) =>
                          DropdownMenuItem(value: t, child: Text(t.label)))
                      .toList(),
                  onChanged: (v) => setLocal(() => type = v ?? type),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: ctx,
                            initialDate: from,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035));
                        if (d != null) setLocal(() => from = d);
                      },
                      child: Text('از ${_jalali(from)}'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        final d = await showDatePicker(
                            context: ctx,
                            initialDate: to,
                            firstDate: DateTime(2020),
                            lastDate: DateTime(2035));
                        if (d != null) setLocal(() => to = d);
                      },
                      child: Text('تا ${_jalali(to)}'),
                    ),
                  ),
                ]),
                if (type == LeaveType.hourly) ...[
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: hoursCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'تعداد ساعت'),
                    validator: (v) {
                      final n = double.tryParse(FaNum.toLatin(v ?? ''));
                      return (n == null || n <= 0)
                          ? 'ساعت مرخصی را درست وارد کنید'
                          : null;
                    },
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'توضیح (اختیاری)'),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('انصراف')),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(ctx, true);
                }
              },
              child: const Text('ثبت درخواست'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    if (employees.isEmpty) {
      employeeName = nameCtrl.text.trim();
      employeeId = 'manual-$employeeName';
    }
    setState(() => _items = [
          LeaveEntry(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            employeeId: employeeId ?? '',
            employeeName: employeeName,
            type: type,
            from: from,
            to: to.isBefore(from) ? from : to,
            hours: double.tryParse(FaNum.toLatin(hoursCtrl.text)) ?? 0,
            note: noteCtrl.text.trim(),
          ),
          ..._items,
        ]);
    await _save();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('درخواست مرخصی ثبت شد و در انتظار تأیید مدیر است.')));
    }
  }

  Future<void> _setStatus(LeaveEntry e, String status) async {
    setState(() => _items = [
          for (final i in _items) i.id == e.id ? i.copyWith(status: status) : i
        ]);
    await _save();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(status == 'approved'
              ? 'مرخصی ${e.employeeName} تأیید شد.'
              : 'مرخصی ${e.employeeName} رد شد.')));
    }
  }

  Future<void> _editQuota(String employeeId, String name) async {
    final ctrl = TextEditingController(
        text: FaNum.convert('${(_quota[employeeId] ?? 26).round()}'));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('سهمیه سالانه $name'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'روز در سال'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ذخیره')),
        ],
      ),
    );
    if (ok != true) return;
    final v = double.tryParse(FaNum.toLatin(ctrl.text));
    if (v == null || v < 0) return;
    setState(() => _quota = {..._quota, employeeId: v});
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final employees = context.watch<AppDatabase>().employees;
    final pending = _items.where((e) => e.status == 'pending').length;
    final filtered = _items.where((e) {
      return switch (_filter) {
        'pending' => e.status == 'pending',
        'approved' => e.status == 'approved',
        'rejected' => e.status == 'rejected',
        _ => true,
      };
    }).toList()
      ..sort((a, b) => a.from.compareTo(b.from));

    return PageScaffold(
      title: 'مرخصی‌ها',
      subtitle: 'ثبت، تأیید و مانده مرخصی پرسنل',
      icon: HugeIcons.strokeRoundedCalendar03,
      floatingAction: FloatingActionButton.extended(
        onPressed: _add,
        backgroundColor: const Color(0xFFBFE35C),
        foregroundColor: Colors.black,
        icon: HugeIcon(icon: HugeIcons.strokeRoundedAdd01, size: 20),
        label: const Text('ثبت مرخصی'),
      ),
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (pending > 0)
                Card(
                  color: const Color(0xFF141416),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  child: ListTile(
                    leading: HugeIcon(
                        icon: HugeIcons.strokeRoundedNotification01,
                        color: const Color(0xFFBFE35C)),
                    title: Text(
                        '${FaNum.ofInt(pending)} درخواست مرخصی در انتظار تأیید شماست',
                        style: const TextStyle(color: Colors.white)),
                  ),
                ),
              const SizedBox(height: 12),
              // مانده مرخصی هر پرسنل
              Text('مانده مرخصی پرسنل',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              if (employees.isEmpty && _items.isEmpty)
                const Text('هنوز پرسنلی ثبت نشده است.',
                    style: TextStyle(color: Colors.grey))
              else
                for (final emp in {
                  for (final e in employees) e.id: e.fullName,
                  for (final i in _items) i.employeeId: i.employeeName,
                }.entries)
                  Builder(builder: (context) {
                    final quota = _quota[emp.key] ?? 26;
                    final used = _usedDays(emp.key);
                    final remaining = quota - used;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                      child: ListTile(
                        leading: Image.asset('assets/icons3d/personnel.png',
                            width: 40, height: 40,
                            errorBuilder: (_, _, _) =>
                                const SizedBox(width: 40)),
                        title: Text(emp.value),
                        subtitle: Text(
                            'سهمیه ${FaNum.ofNum(quota)} روز · استفاده‌شده ${FaNum.ofNum(used)} · مانده ${FaNum.ofNum(remaining)} روز'),
                        trailing: IconButton(
                          icon: HugeIcon(
                              icon: HugeIcons.strokeRoundedSettings01,
                              size: 20),
                          tooltip: 'تنظیم سهمیه',
                          onPressed: () => _editQuota(emp.key, emp.value),
                        ),
                      ),
                    );
                  }),
              const SizedBox(height: 16),
              Wrap(spacing: 8, children: [
                for (final (key, label) in [
                  ('all', 'همه'),
                  ('pending', 'در انتظار'),
                  ('approved', 'تأیید شده'),
                  ('rejected', 'رد شده'),
                ])
                  ChoiceChip(
                    label: Text(label),
                    selected: _filter == key,
                    onSelected: (_) => setState(() => _filter = key),
                  ),
              ]),
              const SizedBox(height: 12),
              if (filtered.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 36),
                  child: Column(children: [
                    Image.asset('assets/icons3d/shifts.png',
                        width: 84, height: 84,
                        errorBuilder: (_, _, _) => const SizedBox(height: 84)),
                    const SizedBox(height: 12),
                    const Text('مرخصی‌ای ثبت نشده است',
                        style:
                            TextStyle(fontFamily: 'Lalezar', fontSize: 20)),
                    const Text(
                        'با دکمه «ثبت مرخصی» اولین درخواست را ثبت کنید.',
                        style: TextStyle(color: Colors.grey)),
                  ]),
                )
              else
                for (var i = 0; i < filtered.length; i++)
                  StaggeredEntrance(
                    index: i,
                    child: Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(
                                      '${filtered[i].employeeName} · ${filtered[i].type.label}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                ),
                                Chip(
                                  label: Text(switch (filtered[i].status) {
                                    'approved' => 'تأیید شده',
                                    'rejected' => 'رد شده',
                                    _ => 'در انتظار',
                                  }),
                                  backgroundColor: switch (filtered[i].status) {
                                    'approved' => const Color(0xFFDFF3E4),
                                    'rejected' => const Color(0xFFF9DEDB),
                                    _ => const Color(0xFFFBF0DC),
                                  },
                                ),
                              ]),
                              const SizedBox(height: 6),
                              Text(filtered[i].type == LeaveType.hourly
                                  ? '${_jalali(filtered[i].from)} · ${FaNum.ofNum(filtered[i].hours)} ساعت'
                                  : '${_jalali(filtered[i].from)} تا ${_jalali(filtered[i].to)} · ${FaNum.ofNum(filtered[i].days)} روز'),
                              if (filtered[i].note.isNotEmpty)
                                Text(filtered[i].note,
                                    style:
                                        const TextStyle(color: Colors.grey)),
                              if (_unpaidDeduction(filtered[i]) > 0)
                                Text(
                                    'کسر از حقوق (بدون حقوق): ${Fmt.money(_unpaidDeduction(filtered[i]))}',
                                    style: const TextStyle(
                                        color: Color(0xFFD96C5F))),
                              if (filtered[i].status == 'pending')
                                Row(children: [
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFFBFE35C),
                                        foregroundColor: Colors.black),
                                    onPressed: () =>
                                        _setStatus(filtered[i], 'approved'),
                                    child: const Text('تأیید'),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () =>
                                        _setStatus(filtered[i], 'rejected'),
                                    child: const Text('رد'),
                                  ),
                                ]),
                            ]),
                      ),
                    ),
                  ),
            ]),
    );
  }
}
