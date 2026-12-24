import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'database/app_database.dart';

/// Overridden in main() with the real database.
final dbProvider = Provider<AppDatabase>((ref) => throw UnimplementedError());
