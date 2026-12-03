import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// مزود وضع المظهر (فاتح / داكن / النظام)؛ يُربط لاحقاً بقاعدة البيانات في T28.
final themeModeProvider = StateProvider<ThemeMode>((ref) => ThemeMode.system);
