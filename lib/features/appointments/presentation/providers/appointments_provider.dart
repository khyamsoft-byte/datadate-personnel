import '../../../../core/models/page_result.dart';
import '../../../../core/utils/jalali.dart';
import '../../../../core/providers/db_bound_provider.dart';
import '../../../../core/models/app_failure.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/appointment.dart';
import '../../../../data/models/enums.dart';
import '../../../../data/repositories/appointment_repository.dart';

/// جست‌وجو، فیلتر، صفحه‌بندی و عملیات نوبت‌ها.
class AppointmentsProvider extends DbBoundProvider {
  AppointmentsProvider(this._repository, AppDatabase db) : super(db) {
    load();
  }

  final AppointmentRepository _repository;

  PageResult<Appointment> _page = PageResult.empty(pageSize: 8);
  AppointmentFilter _filter = const AppointmentFilter();
  bool _loading = true;
  String? _loadNotice;
  bool _busy = false;
  int _pageNumber = 1;
  int _pageSize = 8;
  bool _ascending = false;

  PageResult<Appointment> get page => _page;
  List<Appointment> get items => _page.items;
  AppointmentFilter get filter => _filter;
  bool get loading => _loading;
  String? get loadNotice => _loadNotice;
  bool get busy => _busy;
  int get pageNumber => _pageNumber;
  int get pageSize => _pageSize;

  String get _loadKey =>
      'appointments:${_filter.query}:${_filter.status}:${_filter.serviceId}:'
      '${_filter.employeeId}:${_filter.fromDate}:${_filter.toDate}:'
      '$_pageNumber:$_pageSize:$_ascending';

  Future<void> load({bool force = false}) {
    return loadGuard.run(_loadKey, _load, force: force);
  }

  Future<void> _load(int generation) async {
    _loading = true;
    notifyListeners();
    try {
      _loadNotice = null;
      final page = await _repository.fetchAppointments(
        filter: _filter,
        page: _pageNumber,
        pageSize: _pageSize,
        ascending: _ascending,
      );
      if (!loadGuard.isCurrent(generation)) return;
      _page = page;
    } catch (error) {
      if (!loadGuard.isCurrent(generation)) return;
      _loadNotice = AppFailure.from(
        error,
        fallback: AppErrorKind.fetch,
      ).persianMessage;
      if (_repository is LocalAppointmentRepository) {
        final all = db.appointments;
        _page = PageResult(
          items: all,
          total: all.length,
          page: 1,
          pageSize: _pageSize,
        );
      } else {
        _page = PageResult.empty(pageSize: _pageSize);
      }
    } finally {
      if (loadGuard.isCurrent(generation)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  @override
  void onDatabaseChanged() {
    if (_repository is LocalAppointmentRepository) _loadSilently();
  }

  Future<void> _loadSilently() {
    // تغییر دیتابیس یعنی داده عوض شده؛ پاسخ قبلی نباید یکی شود.
    return loadGuard.run('$_loadKey:silent', _loadSilentlyNow, force: true);
  }

  Future<void> _loadSilentlyNow(int generation) async {
    try {
      var page = await _repository.fetchAppointments(
        filter: _filter,
        page: _pageNumber,
        pageSize: _pageSize,
        ascending: _ascending,
      );
      if (!loadGuard.isCurrent(generation)) return;
      // اگر صفحه فعلی خالی شد به صفحه قبل برگرد.
      if (page.items.isEmpty && _pageNumber > 1) {
        _pageNumber = (page.total / _pageSize).ceil().clamp(1, 999);
        page = await _repository.fetchAppointments(
          filter: _filter,
          page: _pageNumber,
          pageSize: _pageSize,
          ascending: _ascending,
        );
        if (!loadGuard.isCurrent(generation)) return;
      }
      _page = page;
      notifyListeners();
    } catch (error) {
      if (!loadGuard.isCurrent(generation)) return;
      _loadNotice = AppFailure.from(
        error,
        fallback: AppErrorKind.fetch,
      ).persianMessage;
      if (_repository is LocalAppointmentRepository) {
        final all = db.appointments;
        _page = PageResult(
          items: all,
          total: all.length,
          page: 1,
          pageSize: _pageSize,
        );
      } else {
        _page = PageResult.empty(pageSize: _pageSize);
      }
      notifyListeners();
    }
  }

  void setQuery(String query) {
    _filter = _filter.copyWith(query: query);
    _pageNumber = 1;
    load();
  }

  void setStatus(AppointmentStatus? status) {
    _filter = status == null
        ? _filter.copyWith(clearStatus: true)
        : _filter.copyWith(status: status);
    _pageNumber = 1;
    load();
  }

  void setService(String? serviceId) {
    _filter = serviceId == null
        ? _filter.copyWith(clearService: true)
        : _filter.copyWith(serviceId: serviceId);
    _pageNumber = 1;
    load();
  }

  void setEmployee(String? employeeId) {
    _filter = employeeId == null
        ? _filter.copyWith(clearEmployee: true)
        : _filter.copyWith(employeeId: employeeId);
    _pageNumber = 1;
    load();
  }

  void setDateRange(JalaliDate? from, JalaliDate? to) {
    _filter = _filter.copyWith(
      fromDate: from,
      toDate: to,
      clearDates: from == null && to == null,
    );
    _pageNumber = 1;
    load();
  }

  void clearFilters() {
    _filter = AppointmentFilter(query: _filter.query);
    _pageNumber = 1;
    load();
  }

  void goToPage(int page) {
    _pageNumber = page.clamp(1, _page.totalPages == 0 ? 1 : _page.totalPages);
    load();
  }

  void setPageSize(int size) {
    _pageSize = size;
    _pageNumber = 1;
    load();
  }

  void toggleSort() {
    _ascending = !_ascending;
    load();
  }

  // ---------------------------------------------------------------------------
  // عملیات
  // ---------------------------------------------------------------------------

  /// بررسی تداخل زمانی پیش از ثبت.
  Future<Appointment?> checkConflict({
    required String employeeId,
    required DateTime startAt,
    required int durationMinutes,
    String? ignoreId,
  }) {
    return _repository.findConflict(
      employeeId: employeeId,
      startAt: startAt,
      durationMinutes: durationMinutes,
      ignoreId: ignoreId,
    );
  }

  Future<bool> create(Appointment appointment) async {
    _busy = true;
    notifyListeners();
    try {
      await _repository.create(appointment);
      await load(force: true);
      return true;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> update(Appointment appointment) async {
    _busy = true;
    notifyListeners();
    try {
      await _repository.update(appointment);
      await load(force: true);
      return true;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> changeStatus(
    Appointment appointment,
    AppointmentStatus status, {
    String? reason,
  }) async {
    await _repository.changeStatus(appointment, status, reason: reason);
    await load(force: true);
  }

  Future<void> reschedule(Appointment appointment, DateTime newStart) async {
    await _repository.reschedule(appointment, newStart);
    await load(force: true);
  }

  Future<void> delete(String id) async {
    await _repository.delete(id);
    await load(force: true);
  }

  Future<List<Appointment>> forCustomer(String customerId) =>
      _repository.fetchForCustomer(customerId);

  Future<List<Appointment>> forDay(
    DateTime day, {
    String? employeeId,
    String? serviceId,
  }) => _repository.fetchForDay(
    day,
    employeeId: employeeId,
    serviceId: serviceId,
  );

  Future<Appointment?> byId(String id) => _repository.findById(id);

  /// یافتن همگام (برای فرم‌ها).
  Appointment? appointmentById(String id) =>
      _repository is LocalAppointmentRepository ? db.appointmentById(id) : null;

  List<Appointment> get allAppointments =>
      _repository is LocalAppointmentRepository ? db.appointments : const [];
}
