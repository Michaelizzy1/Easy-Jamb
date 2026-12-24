// Codes are easiest to get from Django admin (Activations).
// Here: dart run -DACTIVATION_SECRET=your-secret tool/make_code.dart PHONE_ID
import '../lib/features/premium/activation_code.dart';

void main(List<String> args) {
  if (args.length != 1) {
    print('Usage: dart run tool/make_code.dart STUDENT_PHONE_ID');
    return;
  }
  print(activationCode(args.first));
}
