import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/providers/network_providers.dart';
import '../../../core/storage/local/providers/local_storage_providers.dart';
import 'employee_api.dart';
import 'employee_read_repository.dart';

final employeeApiProvider = Provider<EmployeeApi>(
  (ref) => EmployeeApi(ref.watch(apiClientProvider)),
);

final employeeReadRepositoryProvider = Provider<EmployeeReadRepository>(
  (ref) => EmployeeReadRepository(
    api: ref.watch(employeeApiProvider),
    cache: ref.watch(getResponseCacheRepositoryProvider),
  ),
);
