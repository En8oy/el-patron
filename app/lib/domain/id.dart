import 'package:uuid/uuid.dart';

/// An id no other row has, on this device or another.
String newId() => const Uuid().v4();
