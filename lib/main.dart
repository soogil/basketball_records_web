import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iggys_point/core/router/app_router.dart';
import 'package:iggys_point/views/widgets/main_app_bar.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemChrome, SystemUiMode;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'firebase_options.dart';

void main() async {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  runApp(ProviderScope(child: const BasketballRecordsApp()));
}

class BasketballRecordsApp extends ConsumerWidget {
  const BasketballRecordsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return ScreenUtilInit(
      designSize: Size(1440, 1024),
      builder: (_, __) {
        return MaterialApp.router(
          title: 'IGGYS Point',
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          builder: (context, child) => AdminShortcutScope(child: child!),
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
            useMaterial3: true,
          ),
        );
      },
    );
  }
}
