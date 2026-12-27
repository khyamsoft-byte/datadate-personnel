import 'package:flutter_test/flutter_test.dart';
import 'package:datetime/data/local/app_database.dart';
import 'package:datetime/data/repositories/appointment_repository.dart';
import 'package:datetime/data/repositories/customer_repository.dart';
import 'package:datetime/data/repositories/employee_repository.dart';
import 'package:datetime/data/repositories/service_repository.dart';
import 'support/seeded_database.dart';

void main() {
  group('Datamonck offline startup', () {
    test('local database starts empty with only the owner account', () {
      final database = AppDatabase();

      expect(database.customers, isEmpty);
      expect(database.employees, isEmpty);
      expect(database.services, isEmpty);
      expect(database.appointments, isEmpty);
      expect(database.currentAccessAccount.id, 'owner');
    });

    test('core repositories read local local data without a remote service', () async {
      final database = seededTestDatabase();

      final customers = await LocalCustomerRepository(database).fetchAll();
      final employees = await LocalEmployeeRepository(database).fetchEmployees();
      final services = await LocalServiceRepository(database).fetchServices(onlyActive: true);
      final appointments = await LocalAppointmentRepository(database).fetchAll();

      expect(customers, isNotEmpty);
      expect(employees, isNotEmpty);
      expect(services, isNotEmpty);
      expect(appointments, isNotEmpty);
    });
  });
}
