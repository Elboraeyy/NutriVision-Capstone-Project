import '../entities/home_dashboard.dart';

abstract interface class HomeRepository {
  Stream<void> get changes;
  Future<HomeDashboard> getDashboard();
}
