import 'package:get/get.dart';

class SurplusController extends GetxController {
  final salesHistory = <int>[].obs;
  final producedQuantity = 0.obs;
  final currentStock = 0.obs;

  final averageSales = 0.0.obs;
  final estimatedDemand = 0.obs;
  final potentialSurplus = 0.obs;
  final hasEnoughHistory = false.obs;
}
