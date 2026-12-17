import 'package:flutter/foundation.dart';

class ProfileNotifier {
  ProfileNotifier._();

  static final ValueNotifier<int> revision =
      ValueNotifier<int>(0);

  // Memberitahukan bahwa data profil telah berubah.
  static void notifyChanged() {
    revision.value++;
  }
}