import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import 'package:quincy/Dashboard/View/DashboardScreen.dart';
import 'package:quincy/Dashboard/View/ModeSelectionDialog.dart';
import 'package:quincy/Dashboard/ViewModel/DashboardViewModel.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Food/Schedule/ViewModel/FoodInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Food/ViewMOdel/FoodCheckListViewModel.dart';
import 'package:quincy/Inspections/Food/ViewMOdel/FoodInspectionViewModel.dart';
import 'package:quincy/Inspections/Food/ViewMOdel/FoodPermitViewModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodOperationTypeViewModel.dart';
import 'package:quincy/Inspections/MobileFood/Schedule/ViewModel/MobileFoodInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/MobileFood/ViewModel/MobileFoodCheckListViewModel.dart';
import 'package:quincy/Inspections/MobileFood/ViewModel/MobileFoodInspectionViewModel.dart';
import 'package:quincy/Inspections/MobileFood/ViewModel/MobileFoodPermitViewModel.dart';
import 'package:quincy/Inspections/TempFood/Schedule/ViewModel/TempFoodInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/TempFood/ViewModel/TempFoodChecklistViewModel.dart';
import 'package:quincy/Inspections/TempFood/ViewModel/TempFoodInspectionViewModel.dart';
import 'package:quincy/Inspections/TempFood/ViewModel/TempFoodPermitViewModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/View/login.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/Push/FcmService.dart';
import 'package:quincy/Push/FirebaseOptions.dart';

import 'package:quincy/firebase_options.dart';
import 'package:sqflite/sqflite.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ---- Firebase + FCM ----
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final fcmToken = await FcmService.instance.init();
  debugPrint('🔥 FCM token at startup: $fcmToken');
  // Use it anywhere later with: FcmService.instance.token

  final dbPath = join(await getDatabasesPath(), 'quincy_auth.db');
  debugPrint('📂 DB path: $dbPath');

  // ---- Auto login check ----
  Widget startScreen = const LoginScreen();

  try {
    final db = DBManager.instance;
    if (await db.isLoggedIn()) {
      final savedMode = await db.getAppMode();
      final mode = savedMode == AppMode.ai.name ? AppMode.ai : AppMode.normal;
      startScreen = DashboardScreen(mode: mode);
    }
  } catch (e) {
    debugPrint('❌ Auto login check failed: $e');
    // fall back to LoginScreen
  }

  runApp(
    MultiProvider(
      providers: [
        // ---- Common ----
        ChangeNotifierProvider(create: (_) => LoginViewModel()),
        ChangeNotifierProvider(create: (_) => DashboardViewModel()),
        ChangeNotifierProvider(create: (_) => InspectorViewModel()),

        // ---- Mobile Food ----
        ChangeNotifierProvider(create: (_) => MobileFoodPermitViewModel()),
        ChangeNotifierProvider(create: (_) => MobileFoodInspectionViewModel()),
        ChangeNotifierProvider(create: (_) => MobileFoodChecklistViewModel()),
        ChangeNotifierProvider(create: (_) => MobileFoodOperationTypeViewModel()),
        ChangeNotifierProvider(create: (_) => MobileFoodInspectionScheduleViewModel()),

        // ---- Food ----
        ChangeNotifierProvider(create: (_) => FoodPermitViewModel()),
        ChangeNotifierProvider(create: (_) => FoodChecklistViewModel()),
        ChangeNotifierProvider(create: (_) => FoodInspectionViewModel()),
        ChangeNotifierProvider(create: (_) => FoodInspectionScheduleViewModel()),

        // ---- Temporary Food ----
        ChangeNotifierProvider(create: (_) => TempFoodPermitViewModel()),
        ChangeNotifierProvider(create: (_) => TempFoodChecklistViewModel()),
        ChangeNotifierProvider(create: (_) => TempFoodInspectionViewModel()),
        ChangeNotifierProvider(create: (_) => TempFoodInspectionScheduleViewModel()),
      ],
      child: MyApp(startScreen: startScreen),
    ),
  );
}

class MyApp extends StatelessWidget {
  final Widget startScreen;

  const MyApp({super.key, required this.startScreen});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quincy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
      ),
      home: startScreen,
    );
  }
}