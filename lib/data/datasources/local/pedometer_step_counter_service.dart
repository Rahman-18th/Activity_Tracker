import 'package:flutter/foundation.dart';
import 'package:pedometer/pedometer.dart';
import '../../../domain/repositories/step_counter_service.dart';

class PedometerStepCounterService implements StepCounterService {
  @override
  Stream<int> watchTotalSteps() {
    if (kIsWeb) {
      return const Stream<int>.empty();
    }
    return Pedometer.stepCountStream.map((event) => event.steps);
  }
}
