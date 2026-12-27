import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/models/access_control.dart';
import 'package:datetime/data/models/appointment.dart';
import 'package:datetime/data/models/business_finance.dart';
import 'package:datetime/data/models/customer.dart';
import 'package:datetime/data/models/employee.dart';
import 'package:datetime/data/models/employee_finance.dart';
import 'package:datetime/data/models/employee_hr.dart';
import 'package:datetime/data/models/employee_payroll.dart';
import 'package:datetime/data/models/employee_schedule.dart';
import 'package:datetime/data/models/enums.dart';
import 'package:datetime/data/models/service.dart';
import 'package:datetime/data/models/sms_message.dart';

/// دادهٔ آزمایشی فقط برای تست‌ها؛ اپ واقعی با مجموعه‌های خالی شروع می‌شود.
AppDatabase seededTestDatabase() {
  final db = AppDatabase();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  db.addServiceCategory('ناخن');
  db.addServiceCategory('مو');
  db.addService(const Service(
    id: 'srv-gelish', title: 'ژلیش ناخن', price: 550000, durationMinutes: 40,
    directCost: 100000, category: 'ناخن',
    employeeIds: ['emp-shima', 'emp-zahra'],
  ));
  db.addService(const Service(
    id: 'srv-color', title: 'رنگ مو', price: 800000, durationMinutes: 90,
    directCost: 200000, category: 'مو',
    employeeIds: ['emp-shima', 'emp-sara'],
  ));
  db.addService(const Service(
    id: 'srv-cut', title: 'کوتاهی مو', price: 260000, durationMinutes: 30,
    directCost: 30000, category: 'مو',
    employeeIds: ['emp-sara', 'emp-amir'],
  ));

  final schedule = {
    for (var day = 1; day <= 7; day++)
      day: const [Shift(start: '09:00', end: '18:00')],
  };
  db.addEmployee(Employee(
    id: 'emp-shima', fullName: 'شیما کوه‌ساری', phone: '09120000001',
    title: 'متخصص ناخن', serviceIds: const ['srv-gelish', 'srv-color'],
    schedule: schedule, startedAt: today.subtract(const Duration(days: 400)),
  ));
  db.addEmployee(Employee(
    id: 'emp-zahra', fullName: 'زهرا محمدی', phone: '09120000002',
    title: 'متخصص ناخن', serviceIds: const ['srv-gelish'],
    schedule: schedule, startedAt: today.subtract(const Duration(days: 300)),
  ));
  db.addEmployee(Employee(
    id: 'emp-sara', fullName: 'سارا احمدی', phone: '09120000003',
    title: 'آرایشگر', serviceIds: const ['srv-color', 'srv-cut'],
    schedule: schedule, startedAt: today.subtract(const Duration(days: 200)),
  ));
  db.addEmployee(Employee(
    id: 'emp-amir', fullName: 'امیر رضایی', phone: '09120000004',
    title: 'مدیر داخلی', role: StaffRole.manager,
    serviceIds: const ['srv-cut'], schedule: schedule,
    startedAt: today.subtract(const Duration(days: 500)),
  ));

  db.addEmployee(Employee(
    id: 'emp-neda', fullName: 'ندا کریمی', phone: '09120000005',
    title: 'پذیرش', role: StaffRole.receptionist,
    serviceIds: const ['srv-cut'], schedule: schedule,
    startedAt: today.subtract(const Duration(days: 150)),
  ));

  db.registerAccessAccount(const AccessAccount(
    id: 'demo-staff', name: 'زهرا محمدی', roleId: 'staff',
    employeeId: 'emp-zahra',
  ));
  db.registerAccessAccount(const AccessAccount(
    id: 'demo-manager', name: 'شیما کوه‌ساری', roleId: 'manager',
    employeeId: 'emp-shima',
  ));
  db.registerAccessAccount(const AccessAccount(
    id: 'demo-operator', name: 'ندا کریمی', roleId: 'operator',
    employeeId: 'emp-neda',
  ));
  db.registerAccessAccount(const AccessAccount(
    id: 'demo-accountant', name: 'حسابدار', roleId: 'accountant',
    employeeId: 'emp-sara',
  ));
  db.registerAccessAccount(const AccessAccount(
    id: 'demo-custom', name: 'امیر رضایی', roleId: 'custom_limited',
    employeeId: 'emp-amir',
  ));
  db.registerAccessAccount(const AccessAccount(
    id: 'demo-global-admin', name: 'مدیر کل', roleId: 'global_admin',
  ));

  const customers = [
    Customer(id: 'cus-ali', fullName: 'علی رضایی', phone: '09121234501'),
    Customer(id: 'cus-sara', fullName: 'سارا کریمی', phone: '09121234502'),
    Customer(id: 'cus-maryam', fullName: 'مریم حسینی', phone: '09121234503'),
    Customer(id: 'cus-zahra', fullName: 'زهرا موسوی', phone: '09121234504'),
    Customer(id: 'cus-reza', fullName: 'رضا احمدی', phone: '09121234505'),
    Customer(id: 'cus-neda', fullName: 'ندا صادقی', phone: '09121234506'),
  ];
  for (final customer in customers) {
    db.addCustomer(customer);
  }

  for (final employeeId in ['emp-shima', 'emp-zahra', 'emp-sara', 'emp-amir', 'emp-neda']) {
    db.savePayProfile(EmployeePayProfile(
      employeeId: employeeId,
      method: EmployeePaymentMethod.fixedPlusCommission,
      monthlySalary: 12000000,
      generalRateBps: 3000,
    ));
  }

  for (final employeeId in ['emp-shima', 'emp-zahra', 'emp-sara', 'emp-amir', 'emp-neda']) {
    db.saveSalaryContract(SalaryContract(
      id: 'salary-seed-$employeeId', employeeId: employeeId,
      monthlyBase: 12000000,
      effectiveFrom: today.subtract(const Duration(days: 365)),
    ));
    db.addPerformanceTarget(EmployeePerformanceTarget(
      id: 'target-seed-$employeeId', employeeId: employeeId,
      type: PerformanceTargetType.monthlyRevenue, targetValue: 50000000,
      periodStart: DateTime(today.year, today.month, 1),
      periodEnd: DateTime(today.year, today.month + 1, 0),
    ));
  }

  const employeeIds = ['emp-shima', 'emp-zahra', 'emp-sara', 'emp-amir'];
  const employeeNames = {
    'emp-shima': 'شیما کوه‌ساری',
    'emp-zahra': 'زهرا محمدی',
    'emp-sara': 'سارا احمدی',
    'emp-amir': 'امیر رضایی',
  };
  const serviceIds = ['srv-gelish', 'srv-color', 'srv-cut'];
  const serviceNames = {
    'srv-gelish': 'ژلیش ناخن',
    'srv-color': 'رنگ مو',
    'srv-cut': 'کوتاهی مو',
  };
  const servicePrices = {'srv-gelish': 550000, 'srv-color': 800000, 'srv-cut': 260000};
  const serviceDurations = {'srv-gelish': 40, 'srv-color': 90, 'srv-cut': 30};

  final completedIds = <String>[];
  for (var i = 0; i < 28; i++) {
    final employeeId = employeeIds[i % employeeIds.length];
    final serviceId = serviceIds[i % serviceIds.length];
    final customer = customers[i % customers.length];
    final AppointmentStatus status;
    final DateTime start;
    if (i < 18) {
      status = AppointmentStatus.completed;
      start = today.subtract(Duration(days: 18 - i)).add(Duration(hours: 9 + (i % 6)));
    } else if (i < 22) {
      status = i.isEven ? AppointmentStatus.confirmed : AppointmentStatus.pending;
      start = today.add(Duration(days: i - 17, hours: 10 + (i % 4)));
    } else if (i < 25) {
      status = AppointmentStatus.cancelled;
      start = today.subtract(Duration(days: i - 20)).add(const Duration(hours: 12));
    } else {
      status = AppointmentStatus.noShow;
      start = today.subtract(Duration(days: i - 22)).add(const Duration(hours: 13));
    }
    final id = 'apt-seed-${i + 1}';
    db.addAppointment(Appointment(
      id: id,
      reference: 'OT-${1001 + i}',
      customerId: customer.id,
      customerName: customer.fullName,
      customerPhone: customer.phone,
      serviceIds: [serviceId],
      serviceName: serviceNames[serviceId]!,
      employeeId: employeeId,
      employeeName: employeeNames[employeeId]!,
      startAt: start,
      durationMinutes: serviceDurations[serviceId]!,
      status: status,
      price: servicePrices[serviceId]!,
      createdAt: start.subtract(const Duration(days: 1)),
      cancelReason: status == AppointmentStatus.cancelled ? 'درخواست مشتری' : null,
    ));
    if (status == AppointmentStatus.completed) completedIds.add(id);
  }
  for (final id in completedIds) {
    db.finalizeCompletedAppointment(id);
  }
  // بخشی از دریافت‌ها ثبت شده و بخشی مانده دارد.
  for (var i = 0; i < completedIds.length; i += 2) {
    final appointment = db.appointmentById(completedIds[i])!;
    db.recordAppointmentPayment(
      appointmentId: appointment.id,
      amount: appointment.price.round(),
      method: BusinessPaymentMethod.pos,
      description: 'دریافت کارت',
      createdAt: appointment.startAt.add(const Duration(hours: 1)),
      idempotencyKey: 'seed-payment-$i',
    );
  }

  db.addBusinessExpense(BusinessExpense(
    id: 'exp-seed-1',
    createdAt: today.subtract(const Duration(days: 5)),
    amount: 3000000,
    category: BusinessExpenseCategory.rent,
    description: 'اجاره ماهانه',
    sourceDocumentId: 'rent-doc-1',
    createdBy: 'مدیر کسب‌وکار',
  ));
  db.addBusinessExpense(BusinessExpense(
    id: 'exp-seed-2',
    createdAt: today.subtract(const Duration(days: 3)),
    amount: 700000,
    category: BusinessExpenseCategory.supplies,
    description: 'خرید مواد مصرفی',
    sourceDocumentId: 'supplies-doc-1',
    createdBy: 'مدیر کسب‌وکار',
  ));

  for (var i = 0; i < 5; i++) {
    final day = today.subtract(Duration(days: i));
    db.recordAttendance(AttendanceRecord(
      id: 'att-seed-shima-$i', employeeId: 'emp-shima', date: day,
      type: AttendanceEventType.checkIn,
      at: day.add(const Duration(hours: 9)),
      overtimeMinutes: i == 0 ? 30 : 0,
      lateMinutes: i == 1 ? 15 : 0,
    ));
    db.recordAttendance(AttendanceRecord(
      id: 'att-seed-zahra-$i', employeeId: 'emp-zahra', date: day,
      type: AttendanceEventType.checkIn,
      at: day.add(const Duration(hours: 9, minutes: 5)),
    ));
  }
  db.addEmployeeDocument(EmployeeDocument(
    id: 'doc-seed-1', employeeId: 'emp-shima', title: 'قرارداد کاری',
    type: EmployeeDocumentType.contract, fileName: 'contract.pdf',
    addedAt: today.subtract(const Duration(days: 100)),
    expiresAt: today.add(const Duration(days: 20)),
  ));
  db.addEmployeeNotice(EmployeeNotice(
    id: 'notice-seed-1', employeeId: 'emp-shima',
    title: 'درخواست مرخصی', message: 'درخواست مرخصی ثبت شد.',
    type: EmployeeNoticeType.leaveRequested,
    createdAt: today.subtract(const Duration(days: 1)),
  ));
  db.addEmployeeNotice(EmployeeNotice(
    id: 'notice-seed-2', employeeId: 'emp-shima',
    title: 'نزدیک شدن پایان قرارداد', message: 'قرارداد کاری به‌زودی تمام می‌شود.',
    type: EmployeeNoticeType.contractExpiring,
    createdAt: today.subtract(const Duration(days: 1)),
  ));
  db.addEmployeeNotice(EmployeeNotice(
    id: 'notice-seed-3', employeeId: 'emp-shima',
    title: 'تغییر برنامه کاری', message: 'برنامه کاری به‌روزرسانی شد.',
    type: EmployeeNoticeType.scheduleChanged,
    createdAt: today.subtract(const Duration(days: 1)),
  ));
  db.addEmployeeLeave(EmployeeLeave(
    id: 'leave-seed-1', employeeId: 'emp-zahra',
    startAt: today.add(const Duration(days: 10)),
    endAt: today.add(const Duration(days: 11)),
    type: EmployeeLeaveType.daily,
    createdAt: today.subtract(const Duration(days: 2)),
  ));
  db.updateTemplate(const SmsTemplate(
    key: 'reminder', label: 'یادآوری نوبت',
    body: 'سلام {نام}، نوبت شما فردا ساعت {ساعت} است.', hoursBefore: 24,
  ));
  db.addSms(SmsMessage(
    id: 'sms-seed-1', recipientName: 'علی رضایی', phone: '09121234501',
    templateKey: 'reminder', templateLabel: 'یادآوری نوبت',
    content: 'یادآوری نوبت شما', status: SmsStatus.delivered,
    createdAt: today.subtract(const Duration(days: 1)),
    sentAt: today.subtract(const Duration(days: 1)),
    deliveredAt: today.subtract(const Duration(days: 1)),
  ));
  return db;
}
