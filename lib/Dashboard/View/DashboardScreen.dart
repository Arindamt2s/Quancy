import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:quincy/Inspections/IceRink/View/IceRinkDetailsScreen.dart';
import 'package:quincy/Inspections/IceRink/ViewModel/IceRinkInspectionFormViewModel.dart';
import 'package:quincy/Push/FcmService.dart';
import 'package:quincy/AI/AIBrain.dart';

import 'package:quincy/AI/GeneralAssitant.dart';

import 'package:quincy/AI/ItemAnswerVoiceParser.dart';
import 'package:quincy/AI/SubmitFlowReply.dart';
import 'package:quincy/Dashboard/Model/InspectionMenu.dart';

import 'package:quincy/Dashboard/View/AIGuidePanel.dart';

import 'package:quincy/Dashboard/View/ModeSelectionDialog.dart';
import 'package:quincy/Dashboard/ViewModel/DashboardViewModel.dart';
import 'package:quincy/Dashboard/ViewModel/VoiceAssistantViewModel.dart';

import 'package:quincy/Dashboard/Voice/VoiceCommandParser.dart';
import 'package:quincy/Database/DBManager.dart';
import 'package:quincy/Inspections/Food/Model/FoodPermitModel.dart';
import 'package:quincy/Inspections/Food/Schedule/View/FoodInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Food/Schedule/ViewModel/FoodInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Food/View/FoodIncompleteScreen.dart';

import 'package:quincy/Inspections/MobileFood/View/MobileFoodPermitList.dart';
import 'package:quincy/Inspections/Food/View/FoodPermitListScreen.dart';
import 'package:quincy/Inspections/Food/ViewModel/FoodPermitViewModel.dart';
import 'package:quincy/Inspections/Food/View/FoodDetailsScreen.dart';

import 'package:quincy/Inspections/Food/ViewModel/FoodChecklistViewModel.dart';

import 'package:quincy/Inspections/TempFood/Model/TempFoodPermitModel.dart';
import 'package:quincy/Inspections/TempFood/Schedule/View/TempFoodInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/TempFood/Schedule/ViewModel/TempFoodInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/TempFood/View/TempFoodDetailsScreen.dart';
import 'package:quincy/Inspections/TempFood/View/TempFoodIncompleteScreen.dart';
import 'package:quincy/Inspections/TempFood/View/TempFoodPermitListScreen.dart';
import 'package:quincy/Inspections/TempFood/ViewModel/TempFoodChecklistViewModel.dart';
import 'package:quincy/Inspections/TempFood/ViewModel/TempFoodPermitViewModel.dart';

import 'package:quincy/Inspections/Pool/Model/PoolPermitModel.dart';
import 'package:quincy/Inspections/Pool/Schedule/View/PoolInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Pool/Schedule/ViewModel/PoolInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Pool/View/PoolIncompleteListScreen.dart';
import 'package:quincy/Inspections/Pool/View/PoolPermitListScreen.dart';
import 'package:quincy/Inspections/Pool/ViewModel/PoolChecklistViewModel.dart';
import 'package:quincy/Inspections/Pool/ViewModel/PoolPermitViewModel.dart';

import 'package:quincy/Inspections/Tobacco/Model/TobaccoPermitModel.dart';
import 'package:quincy/Inspections/Tobacco/Schedule/View/TobaccoInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Tobacco/Schedule/ViewModel/TobaccoInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Tobacco/View/TobaccoDetailsScreen.dart';
import 'package:quincy/Inspections/Tobacco/View/TobaccoIncompleteListScreen.dart';
import 'package:quincy/Inspections/Tobacco/View/TobaccoPermitListScreen.dart';
import 'package:quincy/Inspections/Tobacco/ViewModel/TobaccoChecklistViewModel.dart';

import 'package:quincy/Inspections/Tobacco/ViewModel/TobaccoInspectionViewModel.dart';


import 'package:quincy/Inspections/MobileFood/Model/MobileFoodOperationTypeViewModel.dart';
import 'package:quincy/Inspections/MobileFood/Model/MobileFoodPermitModel.dart';
import 'package:quincy/Inspections/MobileFood/Schedule/View/MobileInspectionScheduleView.dart';
import 'package:quincy/Inspections/MobileFood/Schedule/ViewModel/MobileFoodInspectionScheduleViewModel.dart';

import 'package:quincy/Inspections/MobileFood/View/FoodMobileDetailsScreen.dart';
import 'package:quincy/Inspections/MobileFood/View/MobileFoodIncompleteScreen.dart';

import 'package:quincy/Inspections/MobileFood/View/MobileFoodPermitList.dart';

import 'package:quincy/Inspections/MobileFood/ViewModel/MobileFoodChecklistViewModel.dart';

import 'package:quincy/Inspections/MobileFood/ViewModel/MobileFoodPermitViewModel.dart';
import 'package:quincy/Inspections/Tobacco/ViewModel/TobaccoPermitViewModel.dart';

import 'package:quincy/Inspections/Camp/Model/CampPermitModel.dart';
import 'package:quincy/Inspections/Camp/Schedule/View/CampInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Camp/Schedule/ViewModel/CampInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Camp/View/CampIncompleteListScreen.dart';
import 'package:quincy/Inspections/Camp/View/CampPermitListScreen.dart';
import 'package:quincy/Inspections/Camp/ViewModel/CampChecklistViewModel.dart';
import 'package:quincy/Inspections/Camp/ViewModel/CampPermitViewModel.dart';

import 'package:quincy/Inspections/BodyArt/Model/BodyArtPermitModel.dart';
import 'package:quincy/Inspections/BodyArt/View/BodyArtIncompleteListScreen.dart';
import 'package:quincy/Inspections/BodyArt/View/BodyArtPermitListScreen.dart';
import 'package:quincy/Inspections/BodyArt/ViewModel/BodyArtChecklistViewModel.dart';
import 'package:quincy/Inspections/BodyArt/ViewModel/BodyArtPermitViewModel.dart';

import 'package:quincy/Inspections/Hotel/Model/HotelModels.dart';
import 'package:quincy/Inspections/Hotel/View/HotelIncompleteListScreen.dart';
import 'package:quincy/Inspections/Hotel/View/HotelPermitListScreen.dart';
import 'package:quincy/Inspections/Hotel/View/HotelScheduleListScreen.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelChecklistViewModel.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelPermitViewModel.dart';
import 'package:quincy/Inspections/Hotel/ViewModel/HotelScheduleViewModel.dart';

import 'package:quincy/Inspections/Vacancy/Model/VacancyPermitModel.dart';
import 'package:quincy/Inspections/Vacancy/Schedule/View/VacancyInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Vacancy/Schedule/ViewModel/VacancyInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Vacancy/View/VacancyDetailsScreen.dart';
import 'package:quincy/Inspections/Vacancy/View/VacancyIncompleteListScreen.dart';
import 'package:quincy/Inspections/Vacancy/View/VacancyPermitListScreen.dart';
import 'package:quincy/Inspections/Vacancy/ViewModel/VacancyChecklistViewModel.dart';
import 'package:quincy/Inspections/Vacancy/ViewModel/VacancyInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Vacancy/ViewModel/VacancyPermitViewModel.dart';

import 'package:quincy/Inspections/Housing/Model/HousingPermitModel.dart';
import 'package:quincy/Inspections/Housing/Schedule/View/HousingInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Housing/Schedule/ViewModel/HousingInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Housing/View/HousingDetailsScreen.dart';
import 'package:quincy/Inspections/Housing/View/HousingIncompleteListScreen.dart';
import 'package:quincy/Inspections/Housing/View/HousingPermitListScreen.dart';
import 'package:quincy/Inspections/Housing/ViewModel/HousingChecklistViewModel.dart';
import 'package:quincy/Inspections/Housing/ViewModel/HousingInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Housing/ViewModel/HousingPermitViewModel.dart';

import 'package:quincy/Inspections/Rooming/Model/RoomingPermitModel.dart';
import 'package:quincy/Inspections/Rooming/Schedule/View/RoomingInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Rooming/Schedule/ViewModel/RoomingInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Rooming/View/RoomingDetailsScreen.dart';
import 'package:quincy/Inspections/Rooming/View/RoomingIncompleteListScreen.dart';
import 'package:quincy/Inspections/Rooming/View/RoomingPermitListScreen.dart';
import 'package:quincy/Inspections/Rooming/ViewModel/RoomingChecklistViewModel.dart';
import 'package:quincy/Inspections/Rooming/ViewModel/RoomingInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Rooming/ViewModel/RoomingPermitViewModel.dart';

import 'package:quincy/Inspections/ShortTermRental/Model/ShortTermRentalPermitModel.dart';
import 'package:quincy/Inspections/ShortTermRental/Schedule/View/ShortTermRentalInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/ShortTermRental/Schedule/ViewModel/ShortTermRentalInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/ShortTermRental/View/ShortTermRentalDetailsScreen.dart';
import 'package:quincy/Inspections/ShortTermRental/View/ShortTermRentalIncompleteListScreen.dart';
import 'package:quincy/Inspections/ShortTermRental/View/ShortTermRentalPermitListScreen.dart';
import 'package:quincy/Inspections/ShortTermRental/ViewModel/ShortTermRentalChecklistViewModel.dart';
import 'package:quincy/Inspections/ShortTermRental/ViewModel/ShortTermRentalInspectionFormViewModel.dart';
import 'package:quincy/Inspections/ShortTermRental/ViewModel/ShortTermRentalPermitViewModel.dart';
import 'package:quincy/Inspections/Tanning/Model/TanningPermitModel.dart';
import 'package:quincy/Inspections/Tanning/Schedule/View/TanningInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Tanning/Schedule/ViewModel/TanningInspectionScheduleViewModel.dart';
import 'package:quincy/Inspections/Tanning/View/TanningDetailsScreen.dart';
import 'package:quincy/Inspections/Tanning/View/TanningIncompleteListScreen.dart';
import 'package:quincy/Inspections/Tanning/View/TanningPermitListScreen.dart';
import 'package:quincy/Inspections/Tanning/ViewModel/TanningChecklistViewModel.dart';
import 'package:quincy/Inspections/Tanning/ViewModel/TanningInspectionFormViewModel.dart';
import 'package:quincy/Inspections/Tanning/ViewModel/TanningPermitViewModel.dart';
import 'package:quincy/Inspections/IceRink/Model/IceRinkPermitModel.dart';

import 'package:quincy/Inspections/IceRink/View/IceRinkIncompleteListScreen.dart';
import 'package:quincy/Inspections/IceRink/View/IceRinkPermitListScreen.dart';
import 'package:quincy/Inspections/IceRink/ViewModel/IceRinkChecklistViewModel.dart';

import 'package:quincy/Inspections/IceRink/ViewModel/IceRinkPermitViewModel.dart';

import 'package:quincy/Inspections/Rodent/View/RodentDetailsScreen.dart';
import 'package:quincy/Inspections/Rodent/View/RodentIncompleteListScreen.dart';
import 'package:quincy/Inspections/Rodent/View/RodentInspectionScheduleScreen.dart';
import 'package:quincy/Inspections/Rodent/ViewModel/RodentDataViewModel.dart';

import 'package:quincy/InspectionPurpose/ViewModel/InspectionPurposeViewModel.dart';
import 'package:quincy/Inspector/ViewModel/InspectorViewModel.dart';
import 'package:quincy/Login/View/login.dart';
import 'package:quincy/Login/ViewModel/LoginViewModel.dart';
import 'package:quincy/Utilities/SyncStatus.dart';
import 'package:quincy/Utilities/smartLoader.dart';

const Map<String, IconData> _iconMap = {
  'restaurant': Icons.restaurant,
  'tobacco': Icons.smoke_free,
  'nursing': Icons.elderly,
  'pool': Icons.pool,
  'complaint': Icons.report_problem_outlined,
  'food': Icons.fastfood_outlined,
  'temp_food': Icons.storefront_outlined,
  'mobile_food': Icons.local_shipping_outlined,
  'new': Icons.add_circle_outline,
  'incomplete': Icons.pending_actions,
  'schedule': Icons.event_note,
  'camp': Icons.cabin_outlined,
  'body_art': Icons.brush_outlined,
  'hotel': Icons.hotel_outlined,
  'vacancy': Icons.apartment_outlined,
  'housing': Icons.house_outlined,
  'rooming': Icons.night_shelter_outlined,
  'short_term_rental': Icons.holiday_village_outlined,
  'tanning': Icons.wb_sunny_outlined,
  'ice_rink': Icons.ice_skating_outlined,
  'rodent': Icons.pest_control_rodent_outlined,
};

IconData _icon(String key) => _iconMap[key] ?? Icons.folder_outlined;

/// Words ignored when matching a spoken business name.
const Set<String> _businessStopWords = {
  'open', 'start', 'show', 'find', 'search', 'select', 'pick', 'choose',
  'mobile', 'food', 'new', 'incomplete', 'inspection', 'inspections',
  'permit', 'permits', 'schedule', 'schedules', 'my', 'temp', 'temporary',
  'business', 'for', 'a', 'an', 'and', 'of', 'to', 'with', 'list', 'me',
  'tobacco', 'pool', 'pools', 'swimming', 'camp', 'camps', 'nursing',
  'body', 'art', 'tattoo', 'tattoos', 'piercing',
  'hotel', 'hotels', 'motel', 'motels', 'lodging',
  'vacancy', 'vacancies', 'housing', 'rooming', 'roomings',
  'short', 'term', 'rental', 'rentals', 'str',
  'tanning', 'salon', 'salons',
  'ice', 'rink', 'rinks', 'skating',
  'rodent', 'rodents', 'rat', 'rats', 'mouse', 'mice', 'pest', 'pests',
  'management',
};

/// Which schedule list to open.
enum _ScheduleKind {
  food,
  tempFood,
  mobileFood,
  tobacco,
  pool,
  camp,
  hotel,
  vacancy,
  housing,
  rooming,
  shortTermRental,
  tanning,
  rodent,
}

class DashboardScreen extends StatefulWidget {
  final AppMode mode;

  const DashboardScreen({super.key, required this.mode});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final VoiceAssistantViewModel _voiceVM = VoiceAssistantViewModel();
  final Map<int, GlobalKey> _tileKeys = {};

  // Controllers so voice commands can "tap" tiles programmatically.
  // NOTE: On Flutter 3.32+ replace ExpansionTileController with
  // ExpansibleController (same expand/collapse/isExpanded API).
  final Map<int, ExpansionTileController> _inspCtrls = {};
  final Map<String, ExpansionTileController> _catCtrls = {};

  bool get _isAi => widget.mode == AppMode.ai;

  /// Conversation manager: follow-up questions, fuzzy names, DB answers.
  late final VoiceAssistantBrain _brain = VoiceAssistantBrain(
    permits: () => context.read<MobileFoodPermitViewModel>().permits,
    userId: () => context.read<LoginViewModel>().user?.id,
    menuTitles: () => context
        .read<DashboardViewModel>()
        .menu
        .map((m) => m.title)
        .toList(),
    openPermitList: _openPermitList,
    openIncompleteList: _openIncompleteList,
    openInspection: _openInspection,
  );

  /// "Submit my inspection" conversation:
  /// type → business name → date & time (only if needed) → auto submit.
  late final VoiceSubmitFlow _submitFlow = VoiceSubmitFlow(
    userId: () => context.read<LoginViewModel>().user?.id,
  );

  /// Anything outside the app: news, weather, general questions (Claude with
  /// web search) and places (Google Maps).
  final GeneralAssistant _general = GeneralAssistant();

  /// Food permits saved in SQLite – used for voice business-name matching.
  List<FoodPermitModel> _foodPermits = [];

  /// Temporary Food permits saved in SQLite – voice business-name matching.
  List<TempFoodPermitModel> _tempFoodPermits = [];

  /// Tobacco permits saved in SQLite – voice business-name matching.
  List<TobaccoPermitModel> _tobaccoPermits = [];

  /// Pool permits saved in SQLite – voice business-name matching.
  List<PoolPermitModel> _poolPermits = [];

  /// Camp permits (Nursing → Camp) – voice camp-name matching.
  List<CampPermitModel> get _campPermits => _campPermitVM.allPermits;

  /// Body Art permits (Nursing → Body Art) – voice facility-name matching.
  List<BodyArtPermitModel> get _bodyArtPermits => _bodyArtPermitVM.allPermits;

  /// Hotel permits – voice establishment-name matching.
  List<HotelPermitModel> get _hotelPermits => _hotelPermitVM.allPermits;

  /// Vacancy permits – voice address / owner matching.
  List<VacancyPermitModel> get _vacancyPermits => _vacancyPermitVM.allPermits;

  /// Housing permits – voice address / owner matching.
  List<HousingPermitModel> get _housingPermits => _housingPermitVM.allPermits;

  /// Rooming permits – voice establishment / address matching.
  List<RoomingPermitModel> get _roomingPermits => _roomingPermitVM.allPermits;

  /// Short Term Rental permits – voice address / owner matching.
  List<ShortTermRentalPermitModel> get _strPermits => _strPermitVM.allPermits;

  /// Tanning permits – voice establishment / owner matching.
  List<TanningPermitModel> get _tanningPermits =>
      _tanningPermitVM.allPermits;

  /// Ice Rink permits – voice rink name / owner matching.
  List<IceRinkPermitModel> get _iceRinkPermits =>
      _iceRinkPermitVM.allPermits;

  /// "Open schedules" asked "Food or Mobile Food?" → next answer picks one.
  bool _awaitingScheduleChoice = false;

  // ---- API sync / smart loader ----
  bool _syncStarted = false;
  bool _syncRunning = false;
  bool _syncVisible = false;

  /// Full-screen loader only when nothing is saved yet (first sync).
  bool _syncBlocking = false;

  // ---- Push notification → re-sync ----
  StreamSubscription<RemoteMessage>? _pushSub;

  /// A push arrived while a sync was running → run once more afterwards.
  bool _resyncPending = false;

  ExpansionTileController _inspCtrl(int id) =>
      _inspCtrls.putIfAbsent(id, () => ExpansionTileController());

  ExpansionTileController _catCtrl(int inspId, int catId) =>
      _catCtrls.putIfAbsent('${inspId}_$catId', () => ExpansionTileController());

  @override
  void initState() {
    super.initState();

    // Push notification received → call all sync APIs again.
    _pushSub = FcmService.instance.onPushReceived.listen(_onPushReceived);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final loginVM = context.read<LoginViewModel>();
      final dashboardVM = context.read<DashboardViewModel>();

      if (loginVM.user == null) await loginVM.loadSavedUser();
      if (!mounted) return;

      // Fetch permits + sections + section parts + items + operation types
      // + inspectors + inspection schedules + food permits
      // + food sections / section parts / items + food schedules → save to DB
      await _prepareSync();
      if (!mounted) return;
      final sync = _runSync();

      await dashboardVM.loadMenu();

      // First sync: wait for data before the AI starts talking
      if (_syncBlocking) await sync;

      if (!mounted || !_isAi) return;

      _voiceVM.onCommand = _handleVoiceCommand;
      await _voiceVM.init();
      if (!mounted) return;
      await _voiceVM.greet(loginVM.user?.firstName ?? '');
    });
  }

  @override
  void dispose() {
    _pushSub?.cancel();
    _ownChecklistVM?.dispose();
    _ownInspectorVM?.dispose();
    _ownScheduleVM?.dispose();
    _ownFoodPermitVM?.dispose();
    _ownFoodChecklistVM?.dispose();
    _ownFoodScheduleVM?.dispose();
    _ownTempFoodPermitVM?.dispose();
    _ownTempFoodChecklistVM?.dispose();
    _ownTempFoodScheduleVM?.dispose();
    _ownTobaccoPermitVM?.dispose();
    _ownTobaccoChecklistVM?.dispose();
    _ownTobaccoScheduleVM?.dispose();
    _ownPoolPermitVM?.dispose();
    _ownPoolChecklistVM?.dispose();
    _ownPoolScheduleVM?.dispose();
    _ownCampPermitVM?.dispose();
    _ownCampChecklistVM?.dispose();
    _ownCampScheduleVM?.dispose();
    _ownBodyArtPermitVM?.dispose();
    _ownBodyArtChecklistVM?.dispose();
    _ownHotelPermitVM?.dispose();
    _ownHotelChecklistVM?.dispose();
    _ownHotelScheduleVM?.dispose();
    _ownVacancyPermitVM?.dispose();
    _ownVacancyChecklistVM?.dispose();
    _ownVacancyScheduleVM?.dispose();
    _ownHousingPermitVM?.dispose();
    _ownHousingChecklistVM?.dispose();
    _ownHousingScheduleVM?.dispose();
    _ownRoomingPermitVM?.dispose();
    _ownRoomingChecklistVM?.dispose();
    _ownRoomingScheduleVM?.dispose();
    _ownStrPermitVM?.dispose();
    _ownStrChecklistVM?.dispose();
    _ownStrScheduleVM?.dispose();
    _ownTanningPermitVM?.dispose();
    _ownTanningChecklistVM?.dispose();
    _ownTanningScheduleVM?.dispose();
    _ownIceRinkPermitVM?.dispose();
    _ownIceRinkChecklistVM?.dispose();
    _ownRodentDataVM?.dispose();
    _ownPurposeVM?.dispose();
    _opTypesVM.dispose();
    _voiceVM.dispose();
    super.dispose();
  }

  // ---------------- API sync (smart loader) ----------------

  /// Used only if MobileFoodChecklistViewModel is not registered in main.dart.
  MobileFoodChecklistViewModel? _ownChecklistVM;

  /// Used only if InspectorViewModel is not registered in main.dart.
  InspectorViewModel? _ownInspectorVM;

  /// Used only if MobileFoodInspectionScheduleViewModel is not registered
  /// in main.dart.
  MobileFoodInspectionScheduleViewModel? _ownScheduleVM;

  /// Used only if FoodPermitViewModel is not registered in main.dart.
  FoodPermitViewModel? _ownFoodPermitVM;

  /// Used only if FoodChecklistViewModel is not registered in main.dart.
  FoodChecklistViewModel? _ownFoodChecklistVM;

  /// Used only if FoodInspectionScheduleViewModel is not registered
  /// in main.dart.
  FoodInspectionScheduleViewModel? _ownFoodScheduleVM;

  /// Used only if TempFoodPermitViewModel is not registered in main.dart.
  TempFoodPermitViewModel? _ownTempFoodPermitVM;

  /// Used only if TempFoodChecklistViewModel is not registered in main.dart.
  TempFoodChecklistViewModel? _ownTempFoodChecklistVM;

  /// Used only if TempFoodInspectionScheduleViewModel is not registered
  /// in main.dart.
  TempFoodInspectionScheduleViewModel? _ownTempFoodScheduleVM;

  /// Used only if TobaccoPermitViewModel is not registered in main.dart.
  TobaccoPermitViewModel? _ownTobaccoPermitVM;

  /// Used only if TobaccoChecklistViewModel is not registered in main.dart.
  TobaccoChecklistViewModel? _ownTobaccoChecklistVM;

  /// Used only if TobaccoInspectionScheduleViewModel is not registered
  /// in main.dart.
  TobaccoInspectionScheduleViewModel? _ownTobaccoScheduleVM;

  /// Used only if the Pool ViewModels are not registered in main.dart.
  PoolPermitViewModel? _ownPoolPermitVM;
  PoolChecklistViewModel? _ownPoolChecklistVM;
  PoolInspectionScheduleViewModel? _ownPoolScheduleVM;

  /// Used only if the Camp ViewModels are not registered in main.dart.
  CampPermitViewModel? _ownCampPermitVM;
  CampChecklistViewModel? _ownCampChecklistVM;
  CampInspectionScheduleViewModel? _ownCampScheduleVM;

  /// Used only if the Body Art ViewModels are not registered in main.dart.
  BodyArtPermitViewModel? _ownBodyArtPermitVM;
  BodyArtChecklistViewModel? _ownBodyArtChecklistVM;

  /// Used only if the Hotel ViewModels are not registered in main.dart.
  HotelPermitViewModel? _ownHotelPermitVM;
  HotelChecklistViewModel? _ownHotelChecklistVM;
  HotelScheduleViewModel? _ownHotelScheduleVM;

  /// Used only if the Vacancy ViewModels are not registered in main.dart.
  VacancyPermitViewModel? _ownVacancyPermitVM;
  VacancyChecklistViewModel? _ownVacancyChecklistVM;
  VacancyInspectionScheduleViewModel? _ownVacancyScheduleVM;

  /// Used only if the Housing ViewModels are not registered in main.dart.
  HousingPermitViewModel? _ownHousingPermitVM;
  HousingChecklistViewModel? _ownHousingChecklistVM;
  HousingInspectionScheduleViewModel? _ownHousingScheduleVM;

  /// Used only if the Rooming ViewModels are not registered in main.dart.
  RoomingPermitViewModel? _ownRoomingPermitVM;
  RoomingChecklistViewModel? _ownRoomingChecklistVM;
  RoomingInspectionScheduleViewModel? _ownRoomingScheduleVM;

  /// Used only if the Short Term Rental ViewModels are not registered in
  /// main.dart.
  ShortTermRentalPermitViewModel? _ownStrPermitVM;
  ShortTermRentalChecklistViewModel? _ownStrChecklistVM;
  ShortTermRentalInspectionScheduleViewModel? _ownStrScheduleVM;

  /// Used only if the Tanning ViewModels are not registered in main.dart.
  TanningPermitViewModel? _ownTanningPermitVM;
  TanningChecklistViewModel? _ownTanningChecklistVM;
  TanningInspectionScheduleViewModel? _ownTanningScheduleVM;

  /// Used only if the Ice Rink ViewModels are not registered in main.dart.
  IceRinkPermitViewModel? _ownIceRinkPermitVM;
  IceRinkChecklistViewModel? _ownIceRinkChecklistVM;

  /// Used only if RodentDataViewModel is not registered in main.dart.
  RodentDataViewModel? _ownRodentDataVM;

  /// Used only if InspectionPurposeViewModel is not registered in main.dart.
  InspectionPurposeViewModel? _ownPurposeVM;

  /// <type>/inspection-purpose (15 APIs) → inspection_purposes table.
  InspectionPurposeViewModel get _purposeVM {
    try {
      return Provider.of<InspectionPurposeViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownPurposeVM ??= InspectionPurposeViewModel();
    }
  }

  /// operation-types API → mobile_food_operation_types table
  final MobileFoodOperationTypeViewModel _opTypesVM =
      MobileFoodOperationTypeViewModel();

  /// The app-wide checklist ViewModel, or a local one as a safe fallback.
  MobileFoodChecklistViewModel get _checklistVM {
    try {
      return Provider.of<MobileFoodChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ MobileFoodChecklistViewModel is not registered in '
          'main.dart – using a local instance.');
      return _ownChecklistVM ??= MobileFoodChecklistViewModel();
    }
  }

  /// inspector API → inspectors table.
  InspectorViewModel get _inspectorVM {
    try {
      return Provider.of<InspectorViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ InspectorViewModel is not registered in '
          'main.dart – using a local instance.');
      return _ownInspectorVM ??= InspectorViewModel();
    }
  }

  /// mobile-food/get-inspection-shedules → mobile_food_inspection_schedules.
  MobileFoodInspectionScheduleViewModel get _scheduleVM {
    try {
      return Provider.of<MobileFoodInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ MobileFoodInspectionScheduleViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownScheduleVM ??= MobileFoodInspectionScheduleViewModel();
    }
  }

  /// food/get-permit-list API → food_permits table.
  FoodPermitViewModel get _foodPermitVM {
    try {
      return Provider.of<FoodPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ FoodPermitViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownFoodPermitVM ??= FoodPermitViewModel();
    }
  }

  /// food sections / section parts / items → food checklist tables.
  FoodChecklistViewModel get _foodChecklistVM {
    try {
      return Provider.of<FoodChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ FoodChecklistViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownFoodChecklistVM ??= FoodChecklistViewModel();
    }
  }

  /// food/get-inspection-shedules → food_inspection_schedules table.
  FoodInspectionScheduleViewModel get _foodScheduleVM {
    try {
      return Provider.of<FoodInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ FoodInspectionScheduleViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownFoodScheduleVM ??= FoodInspectionScheduleViewModel();
    }
  }

  /// temp-food/get-permit-list API → temp_food_permits table.
  TempFoodPermitViewModel get _tempFoodPermitVM {
    try {
      return Provider.of<TempFoodPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TempFoodPermitViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTempFoodPermitVM ??= TempFoodPermitViewModel();
    }
  }

  /// temp-food sections / section parts / items → temp food checklist tables.
  TempFoodChecklistViewModel get _tempFoodChecklistVM {
    try {
      return Provider.of<TempFoodChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TempFoodChecklistViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTempFoodChecklistVM ??= TempFoodChecklistViewModel();
    }
  }

  /// temp-food/get-inspection-shedules-by-pagination
  /// → temp_food_inspection_schedules table.
  TempFoodInspectionScheduleViewModel get _tempFoodScheduleVM {
    try {
      return Provider.of<TempFoodInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TempFoodInspectionScheduleViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTempFoodScheduleVM ??= TempFoodInspectionScheduleViewModel();
    }
  }

  /// tobacco/get-permit-list-by-pagination → tobacco_permits table.
  TobaccoPermitViewModel get _tobaccoPermitVM {
    try {
      return Provider.of<TobaccoPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TobaccoPermitViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTobaccoPermitVM ??= TobaccoPermitViewModel();
    }
  }

  /// tobacco/get-section-details → tobacco checklist tables.
  TobaccoChecklistViewModel get _tobaccoChecklistVM {
    try {
      return Provider.of<TobaccoChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TobaccoChecklistViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTobaccoChecklistVM ??= TobaccoChecklistViewModel();
    }
  }

  /// tobacco/get-inspection-schedules-by-pagination
  /// → tobacco_inspection_schedules table.
  TobaccoInspectionScheduleViewModel get _tobaccoScheduleVM {
    try {
      return Provider.of<TobaccoInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      debugPrint('⚠️ TobaccoInspectionScheduleViewModel is not registered '
          'in main.dart – using a local instance.');
      return _ownTobaccoScheduleVM ??= TobaccoInspectionScheduleViewModel();
    }
  }

  /// pool/get-permit-list-by-pagination → pool_permits table.
  PoolPermitViewModel get _poolPermitVM {
    try {
      return Provider.of<PoolPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownPoolPermitVM ??= PoolPermitViewModel();
    }
  }

  /// pool/items-list → pool_items table.
  PoolChecklistViewModel get _poolChecklistVM {
    try {
      return Provider.of<PoolChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownPoolChecklistVM ??= PoolChecklistViewModel();
    }
  }

  /// pool/get-inspection-shedules-by-pagination
  /// → pool_inspection_schedules table.
  PoolInspectionScheduleViewModel get _poolScheduleVM {
    try {
      return Provider.of<PoolInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownPoolScheduleVM ??= PoolInspectionScheduleViewModel();
    }
  }

  /// camp/get-permit-list-by-pagination → camp_permits table.
  CampPermitViewModel get _campPermitVM {
    try {
      return Provider.of<CampPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownCampPermitVM ??= CampPermitViewModel();
    }
  }

  /// camp/sections-list + camp/items-list → camp checklist tables.
  CampChecklistViewModel get _campChecklistVM {
    try {
      return Provider.of<CampChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownCampChecklistVM ??= CampChecklistViewModel();
    }
  }

  /// camp/get-inspection-shedules-by-pagination
  /// → camp_inspection_schedules table.
  CampInspectionScheduleViewModel get _campScheduleVM {
    try {
      return Provider.of<CampInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownCampScheduleVM ??= CampInspectionScheduleViewModel();
    }
  }

  /// body-art/get-permit-list-by-pagination → body_art_permits table.
  BodyArtPermitViewModel get _bodyArtPermitVM {
    try {
      return Provider.of<BodyArtPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownBodyArtPermitVM ??= BodyArtPermitViewModel();
    }
  }

  /// body-art/items-list → body_art_items table.
  BodyArtChecklistViewModel get _bodyArtChecklistVM {
    try {
      return Provider.of<BodyArtChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownBodyArtChecklistVM ??= BodyArtChecklistViewModel();
    }
  }

  /// hotel/get-permit-list-by-pagination → hotel_permits table.
  HotelPermitViewModel get _hotelPermitVM {
    try {
      return Provider.of<HotelPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      // Shares the Dashboard's checklist ViewModel (not disposed by it).
      return _ownHotelPermitVM ??=
          HotelPermitViewModel(checklist: _hotelChecklistVM);
    }
  }

  /// hotel/sections-list + hotel/items-list → hotel_sections / hotel_items.
  HotelChecklistViewModel get _hotelChecklistVM {
    try {
      return Provider.of<HotelChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownHotelChecklistVM ??= HotelChecklistViewModel();
    }
  }

  /// hotel/get-inspection-shedules-by-pagination
  /// → hotel_inspection_schedules table.
  HotelScheduleViewModel get _hotelScheduleVM {
    try {
      return Provider.of<HotelScheduleViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownHotelScheduleVM ??= HotelScheduleViewModel();
    }
  }

  /// vacancy/get-permit-list-by-pagination → vacancy_permits table.
  VacancyPermitViewModel get _vacancyPermitVM {
    try {
      return Provider.of<VacancyPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownVacancyPermitVM ??= VacancyPermitViewModel();
    }
  }

  /// vacancy/sections-list + vacancy/items-list
  /// → vacancy_sections / vacancy_items.
  VacancyChecklistViewModel get _vacancyChecklistVM {
    try {
      return Provider.of<VacancyChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownVacancyChecklistVM ??= VacancyChecklistViewModel();
    }
  }

  /// vacancy/get-inspection-shedules-by-pagination
  /// → vacancy_inspection_schedules table.
  VacancyInspectionScheduleViewModel get _vacancyScheduleVM {
    try {
      return Provider.of<VacancyInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownVacancyScheduleVM ??= VacancyInspectionScheduleViewModel();
    }
  }

  /// housing/get-permit-list-by-pagination → housing_permits table.
  HousingPermitViewModel get _housingPermitVM {
    try {
      return Provider.of<HousingPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownHousingPermitVM ??= HousingPermitViewModel();
    }
  }

  /// housing/sections-list + housing/items-list
  /// → housing_sections / housing_items.
  HousingChecklistViewModel get _housingChecklistVM {
    try {
      return Provider.of<HousingChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownHousingChecklistVM ??= HousingChecklistViewModel();
    }
  }

  /// housing/get-inspection-shedules-by-pagination
  /// → housing_inspection_schedules table.
  HousingInspectionScheduleViewModel get _housingScheduleVM {
    try {
      return Provider.of<HousingInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownHousingScheduleVM ??= HousingInspectionScheduleViewModel();
    }
  }

  /// rooming/get-permit-list-by-pagination → rooming_permits table.
  RoomingPermitViewModel get _roomingPermitVM {
    try {
      return Provider.of<RoomingPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownRoomingPermitVM ??= RoomingPermitViewModel();
    }
  }

  /// rooming/section-list + rooming/items-list
  /// → rooming_sections / rooming_items.
  RoomingChecklistViewModel get _roomingChecklistVM {
    try {
      return Provider.of<RoomingChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownRoomingChecklistVM ??= RoomingChecklistViewModel();
    }
  }

  /// rooming/get-inspection-shedules-by-pagination
  /// → rooming_inspection_schedules table.
  RoomingInspectionScheduleViewModel get _roomingScheduleVM {
    try {
      return Provider.of<RoomingInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownRoomingScheduleVM ??= RoomingInspectionScheduleViewModel();
    }
  }

  /// short-term-rental/get-permit-list-by-pagination
  /// → short_term_rental_permits table.
  ShortTermRentalPermitViewModel get _strPermitVM {
    try {
      return Provider.of<ShortTermRentalPermitViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownStrPermitVM ??= ShortTermRentalPermitViewModel();
    }
  }

  /// short-term-rental/sections-list + short-term-rental/items-list
  /// → short_term_rental_sections / short_term_rental_items.
  ShortTermRentalChecklistViewModel get _strChecklistVM {
    try {
      return Provider.of<ShortTermRentalChecklistViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownStrChecklistVM ??= ShortTermRentalChecklistViewModel();
    }
  }

  /// short-term-rental/get-inspection-shedules-by-pagination
  /// → short_term_rental_inspection_schedules table.
  ShortTermRentalInspectionScheduleViewModel get _strScheduleVM {
    try {
      return Provider.of<ShortTermRentalInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownStrScheduleVM ??= ShortTermRentalInspectionScheduleViewModel();
    }
  }

  /// tanning/get-permit-list-by-pagination → tanning_permits table.
  TanningPermitViewModel get _tanningPermitVM {
    try {
      return Provider.of<TanningPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownTanningPermitVM ??= TanningPermitViewModel();
    }
  }

  /// tanning/items-list → tanning_items (no sections).
  TanningChecklistViewModel get _tanningChecklistVM {
    try {
      return Provider.of<TanningChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownTanningChecklistVM ??= TanningChecklistViewModel();
    }
  }

  /// tanning/get-inspection-shedules-by-pagination
  /// → tanning_inspection_schedules table.
  TanningInspectionScheduleViewModel get _tanningScheduleVM {
    try {
      return Provider.of<TanningInspectionScheduleViewModel>(context,
          listen: false);
    } on ProviderNotFoundException {
      return _ownTanningScheduleVM ??= TanningInspectionScheduleViewModel();
    }
  }

  /// ice-rink/get-permit-list-by-pagination → ice_rink_permits table.
  IceRinkPermitViewModel get _iceRinkPermitVM {
    try {
      return Provider.of<IceRinkPermitViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownIceRinkPermitVM ??= IceRinkPermitViewModel();
    }
  }

  /// ice-rink/sections-list + ice-rink/items-list
  /// → ice_rink_sections / ice_rink_items.
  IceRinkChecklistViewModel get _iceRinkChecklistVM {
    try {
      return Provider.of<IceRinkChecklistViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownIceRinkChecklistVM ??= IceRinkChecklistViewModel();
    }
  }

  /// rodent/get-complaint-list-by-pagination + rodent/schedule-list
  /// + rodent/sections-list + rodent/items-list → rodent tables.
  RodentDataViewModel get _rodentDataVM {
    try {
      return Provider.of<RodentDataViewModel>(context, listen: false);
    } on ProviderNotFoundException {
      return _ownRodentDataVM ??= RodentDataViewModel();
    }
  }

  /// Reloads the saved pool permits (for voice business names).
  Future<void> _reloadPoolPermits() async {
    try {
      _poolPermits = await DBManager.instance.getPoolPermits();
    } catch (e) {
      debugPrint('⚠️ Pool permits DB read error: $e');
    }
  }

  /// Reloads the saved tobacco permits (for voice business names).
  Future<void> _reloadTobaccoPermits() async {
    try {
      _tobaccoPermits = await DBManager.instance.getTobaccoPermits();
    } catch (e) {
      debugPrint('⚠️ Tobacco permits DB read error: $e');
    }
  }

  /// Reloads the saved temporary food permits (for voice business names).
  Future<void> _reloadTempFoodPermits() async {
    try {
      _tempFoodPermits = await DBManager.instance.getTempFoodPermits();
    } catch (e) {
      debugPrint('⚠️ Temp Food permits DB read error: $e');
    }
  }

  /// Reloads the saved food permits (for voice business names).
  Future<void> _reloadFoodPermits() async {
    try {
      _foodPermits = await DBManager.instance.getFoodPermits();
    } catch (e) {
      debugPrint('⚠️ Food permits DB read error: $e');
    }
  }

  /// Called for every push notification (foreground or tapped).
  void _onPushReceived(RemoteMessage message) {
    if (!mounted) return;

    // Optional: only sync for specific pushes, e.g. server sends
    // data: { "type": "sync" }
    // if (message.data['type'] != 'sync') return;

    if (_syncRunning) {
      debugPrint('🔔 Push received during sync → will sync again after');
      _resyncPending = true;
      return;
    }
    debugPrint('🔔 Push received → syncing APIs');
    _startSync();
  }

  /// App bar "Sync" button: calls every sync API again (same as Retry /
  /// a push notification). While a sync is already running it just shows
  /// the loader. When it ends, a message says whether everything synced.
  Future<void> _onManualSync() async {
    if (_syncRunning) {
      setState(() => _syncVisible = true); // show the running sync
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Syncing all data…'),
        duration: Duration(seconds: 2),
      ));

    await _startSync();
    if (!mounted) return;

    final tasks = _syncTasks(
      context.read<MobileFoodPermitViewModel>(),
      _checklistVM,
      _inspectorVM,
      _scheduleVM,
      _foodPermitVM,
      _foodChecklistVM,
      _foodScheduleVM,
    );
    final failed = tasks.where((t) => t.status != SyncStatus.done).length;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(failed == 0
            ? 'All data is up to date.'
            : '$failed of ${tasks.length} lists could not be synced. '
                'Saved data is still available – tap Retry to try again.'),
        backgroundColor:
            failed == 0 ? const Color(0xFF2E7D32) : const Color(0xFFD32F2F),
      ));
  }

  /// Prepare + run (used by Retry and by push notifications).
  Future<void> _startSync() async {
    if (_syncRunning) return;
    await _prepareSync();
    await _runSync();
  }

  /// Loads what is already saved and decides blocking vs compact loader.
  Future<void> _prepareSync() async {
    final permitVM = context.read<MobileFoodPermitViewModel>();
    final checklistVM = _checklistVM;
    final inspectorVM = _inspectorVM;
    final scheduleVM = _scheduleVM;
    final foodPermitVM = _foodPermitVM;
    final foodChecklistVM = _foodChecklistVM;
    final foodScheduleVM = _foodScheduleVM;
    final tempFoodPermitVM = _tempFoodPermitVM;
    final tempFoodChecklistVM = _tempFoodChecklistVM;
    final tempFoodScheduleVM = _tempFoodScheduleVM;
    final tobaccoPermitVM = _tobaccoPermitVM;
    final tobaccoChecklistVM = _tobaccoChecklistVM;
    final tobaccoScheduleVM = _tobaccoScheduleVM;
    final poolPermitVM = _poolPermitVM;
    final poolChecklistVM = _poolChecklistVM;
    final poolScheduleVM = _poolScheduleVM;
    final campPermitVM = _campPermitVM;
    final campChecklistVM = _campChecklistVM;
    final campScheduleVM = _campScheduleVM;
    final bodyArtPermitVM = _bodyArtPermitVM;
    final bodyArtChecklistVM = _bodyArtChecklistVM;
    final hotelPermitVM = _hotelPermitVM;
    final hotelChecklistVM = _hotelChecklistVM;
    final hotelScheduleVM = _hotelScheduleVM;
    final vacancyPermitVM = _vacancyPermitVM;
    final vacancyChecklistVM = _vacancyChecklistVM;
    final vacancyScheduleVM = _vacancyScheduleVM;
    final housingPermitVM = _housingPermitVM;
    final housingChecklistVM = _housingChecklistVM;
    final housingScheduleVM = _housingScheduleVM;
    final rodentDataVM = _rodentDataVM;
    final roomingPermitVM = _roomingPermitVM;
    final roomingChecklistVM = _roomingChecklistVM;
    final roomingScheduleVM = _roomingScheduleVM;
    final strPermitVM = _strPermitVM;
    final strChecklistVM = _strChecklistVM;
    final strScheduleVM = _strScheduleVM;
    final tanningPermitVM = _tanningPermitVM;
    final tanningChecklistVM = _tanningChecklistVM;
    final tanningScheduleVM = _tanningScheduleVM;
    final iceRinkPermitVM = _iceRinkPermitVM;
    final iceRinkChecklistVM = _iceRinkChecklistVM;
    final purposeVM = _purposeVM;
    await Future.wait([
      permitVM.loadLocalPermits(),
      checklistVM.loadLocal(),
      _opTypesVM.loadFromDb(),
      inspectorVM.loadFromDb(),
      scheduleVM.loadFromDb(),
      foodPermitVM.loadFromDb(),
      foodChecklistVM.loadLocal(),
      foodScheduleVM.loadFromDb(),
      _reloadFoodPermits(),
      tempFoodPermitVM.loadFromDb(),
      tempFoodChecklistVM.loadLocal(),
      tempFoodScheduleVM.loadFromDb(),
      _reloadTempFoodPermits(),
      tobaccoPermitVM.loadFromDb(),
      tobaccoChecklistVM.loadLocal(),
      tobaccoScheduleVM.loadFromDb(),
      _reloadTobaccoPermits(),
      poolPermitVM.loadFromDb(),
      poolChecklistVM.loadLocal(),
      poolScheduleVM.loadFromDb(),
      _reloadPoolPermits(),
      campPermitVM.loadFromDb(),
      campChecklistVM.loadLocal(),
      campScheduleVM.loadFromDb(),
      bodyArtPermitVM.loadFromDb(),
      bodyArtChecklistVM.loadLocal(),
      hotelPermitVM.loadFromDb(),
      hotelChecklistVM.loadLocal(),
      hotelScheduleVM.loadFromDb(),
      vacancyPermitVM.loadFromDb(),
      vacancyChecklistVM.loadLocal(),
      vacancyScheduleVM.loadFromDb(),
      housingPermitVM.loadFromDb(),
      housingChecklistVM.loadLocal(),
      housingScheduleVM.loadFromDb(),
      rodentDataVM.loadLocal(),
      roomingPermitVM.loadFromDb(),
      roomingChecklistVM.loadLocal(),
      roomingScheduleVM.loadFromDb(),
      strPermitVM.loadFromDb(),
      strChecklistVM.loadLocal(),
      strScheduleVM.loadFromDb(),
      tanningPermitVM.loadFromDb(),
      tanningChecklistVM.loadLocal(),
      tanningScheduleVM.loadFromDb(),
      iceRinkPermitVM.loadFromDb(),
      iceRinkChecklistVM.loadLocal(),
      purposeVM.loadFromDb(), // Purpose of Inspection lists
    ]);
    if (!mounted) return;
    // Schedules, food / temp food permits and their checklists are NOT part of the
    // blocking check, so a new / failing API never blocks the whole app
    // on every launch.
    _syncBlocking = permitVM.permits.isEmpty ||
        !checklistVM.hasLocalData ||
        _opTypesVM.operationTypes.isEmpty ||
        !inspectorVM.hasData;
  }

  /// Calls all APIs in parallel and saves each response to its table.
  Future<void> _runSync() async {
    if (_syncRunning || !mounted) return;
    final permitVM = context.read<MobileFoodPermitViewModel>();
    final checklistVM = _checklistVM;
    final inspectorVM = _inspectorVM;
    final scheduleVM = _scheduleVM;
    final foodPermitVM = _foodPermitVM;
    final foodChecklistVM = _foodChecklistVM;
    final foodScheduleVM = _foodScheduleVM;
    final tempFoodPermitVM = _tempFoodPermitVM;
    final tempFoodChecklistVM = _tempFoodChecklistVM;
    final tempFoodScheduleVM = _tempFoodScheduleVM;
    final tobaccoPermitVM = _tobaccoPermitVM;
    final tobaccoChecklistVM = _tobaccoChecklistVM;
    final tobaccoScheduleVM = _tobaccoScheduleVM;
    final poolPermitVM = _poolPermitVM;
    final poolChecklistVM = _poolChecklistVM;
    final poolScheduleVM = _poolScheduleVM;
    final campPermitVM = _campPermitVM;
    final campChecklistVM = _campChecklistVM;
    final campScheduleVM = _campScheduleVM;
    final bodyArtPermitVM = _bodyArtPermitVM;
    final bodyArtChecklistVM = _bodyArtChecklistVM;
    final hotelPermitVM = _hotelPermitVM;
    final hotelChecklistVM = _hotelChecklistVM;
    final hotelScheduleVM = _hotelScheduleVM;
    final vacancyPermitVM = _vacancyPermitVM;
    final vacancyChecklistVM = _vacancyChecklistVM;
    final vacancyScheduleVM = _vacancyScheduleVM;
    final housingPermitVM = _housingPermitVM;
    final housingChecklistVM = _housingChecklistVM;
    final housingScheduleVM = _housingScheduleVM;
    final rodentDataVM = _rodentDataVM;
    final roomingPermitVM = _roomingPermitVM;
    final roomingChecklistVM = _roomingChecklistVM;
    final roomingScheduleVM = _roomingScheduleVM;
    final strPermitVM = _strPermitVM;
    final strChecklistVM = _strChecklistVM;
    final strScheduleVM = _strScheduleVM;
    final tanningPermitVM = _tanningPermitVM;
    final tanningChecklistVM = _tanningChecklistVM;
    final tanningScheduleVM = _tanningScheduleVM;
    final iceRinkPermitVM = _iceRinkPermitVM;
    final iceRinkChecklistVM = _iceRinkChecklistVM;
    final purposeVM = _purposeVM;

    setState(() {
      _syncStarted = true;
      _syncRunning = true;
      _syncVisible = true;
    });

    await Future.wait([
      permitVM.fetchPermits(), // get-permit-list
      checklistVM.syncAll(), // sections-list + section-parts-list + items-list
      _opTypesVM.syncOperationTypes(), // operation-types → DB
      inspectorVM.syncInspectors(), // inspector → inspectors table
      scheduleVM.syncSchedules(), // mobile food schedules (paged)
      foodPermitVM.syncPermits(), // food/get-permit-list → food_permits table
      foodChecklistVM.sync(), // food sections + section parts + items → DB
      foodScheduleVM.syncSchedules(), // food schedules (paged)
      tempFoodPermitVM.syncPermits(), // temp-food/get-permit-list
      tempFoodChecklistVM.sync(), // temp food sections + parts + items → DB
      tempFoodScheduleVM.syncSchedules(), // temp food schedules (paged)
      tobaccoPermitVM.syncPermits(), // tobacco/get-permit-list-by-pagination
      tobaccoChecklistVM.sync(), // tobacco/get-section-details → DB
      tobaccoScheduleVM.syncSchedules(), // tobacco schedules (paged)
      poolPermitVM.refresh(), // pool/get-permit-list-by-pagination
      poolChecklistVM.sync(), // pool/items-list → DB
      poolScheduleVM.refresh(), // pool schedules (paged)
      campPermitVM.syncPermits(), // camp/get-permit-list-by-pagination
      campChecklistVM.sync(), // camp/sections-list + camp/items-list → DB
      campScheduleVM.syncSchedules(), // camp schedules (paged)
      bodyArtPermitVM.syncPermits(), // body-art/get-permit-list-by-pagination
      bodyArtChecklistVM.sync(), // body-art/items-list → DB
      hotelPermitVM.syncPermits(), // hotel/get-permit-list-by-pagination
      hotelChecklistVM.sync(), // hotel/sections-list + hotel/items-list → DB
      hotelScheduleVM.syncSchedules(), // hotel schedules (paged)
      vacancyPermitVM.refresh(), // vacancy/get-permit-list-by-pagination
      vacancyChecklistVM.sync(), // vacancy/sections-list + items-list → DB
      vacancyScheduleVM.refresh(), // vacancy schedules (paged)
      housingPermitVM.refresh(), // housing/get-permit-list-by-pagination
      housingChecklistVM.sync(), // housing/sections-list + items-list → DB
      housingScheduleVM.refresh(), // housing schedules (paged)
      roomingPermitVM.refresh(), // rooming/get-permit-list-by-pagination
      roomingChecklistVM.sync(), // rooming/section-list + items-list → DB
      roomingScheduleVM.refresh(), // rooming schedules (paged)
      strPermitVM.refresh(), // short-term-rental/get-permit-list-by-pagination
      strChecklistVM.sync(), // short-term-rental/sections-list + items-list
      strScheduleVM.refresh(), // short term rental schedules (paged)
      tanningPermitVM.refresh(), // tanning/get-permit-list-by-pagination
      tanningChecklistVM.sync(), // tanning/items-list
      tanningScheduleVM.refresh(), // tanning schedules (paged)
      iceRinkPermitVM.refresh(), // ice-rink/get-permit-list-by-pagination
      iceRinkChecklistVM.sync(), // ice-rink/sections-list + items-list
      // rodent complaints + schedules + sections + items → DB
      rodentDataVM.sync(),
      // <type>/inspection-purpose ×15 → inspection_purposes table
      purposeVM.sync(),
    ]);
    if (!mounted) return;

    // Schedules were read back while permits were still syncing in
    // parallel → re-read so business names / permit numbers are joined.
    await Future.wait([
      scheduleVM.loadFromDb(),
      foodScheduleVM.loadFromDb(),
      _reloadFoodPermits(),
      tempFoodScheduleVM.loadFromDb(),
      _reloadTempFoodPermits(),
      tobaccoScheduleVM.loadFromDb(),
      _reloadTobaccoPermits(),
      poolScheduleVM.loadFromDb(),
      _reloadPoolPermits(),
      campScheduleVM.loadFromDb(), // joins the camp names
      hotelScheduleVM.loadFromDb(), // joins the hotel names / permit numbers
      vacancyScheduleVM.loadFromDb(), // joins the vacancy addresses / permits
      housingScheduleVM.loadFromDb(), // joins the housing addresses / permits
      roomingScheduleVM.loadFromDb(), // joins the rooming names / permits
      strScheduleVM.loadFromDb(), // joins the rental addresses / permits
      tanningScheduleVM.loadFromDb(), // joins the establishment names
    ]);
    if (!mounted) return;

    setState(() => _syncRunning = false);

    // A push came in while this sync was running → sync once more.
    if (_resyncPending) {
      _resyncPending = false;
      unawaited(_startSync());
      return;
    }

    // Everything downloaded → show "up to date" briefly, then hide.
    final allOk = _syncTasks(permitVM, checklistVM, inspectorVM, scheduleVM,
            foodPermitVM, foodChecklistVM, foodScheduleVM)
        .every((t) => t.status == SyncStatus.done);
    if (allOk) {
      await Future.delayed(const Duration(milliseconds: 1400));
      if (mounted && !_syncRunning) setState(() => _syncVisible = false);
    }
  }

  SyncStatus _permitStatus(MobileFoodPermitViewModel vm) {
    if (!_syncStarted) return SyncStatus.pending;
    if (vm.isLoading) return SyncStatus.loading;
    if (vm.isOffline) {
      return vm.permits.isEmpty ? SyncStatus.failed : SyncStatus.offline;
    }
    return SyncStatus.done;
  }

  SyncStatus _opTypesStatus() {
    if (!_syncStarted) return SyncStatus.pending;
    if (_opTypesVM.isLoading) return SyncStatus.loading;
    if (_opTypesVM.error != null) {
      return _opTypesVM.operationTypes.isEmpty
          ? SyncStatus.failed
          : SyncStatus.offline;
    }
    return SyncStatus.done;
  }

  /// Shared rule: loading → loading, error + saved rows → offline,
  /// error + nothing saved → failed, otherwise done.
  SyncStatus _vmStatus({
    required bool isLoading,
    required String? error,
    required bool hasData,
  }) {
    if (!_syncStarted) return SyncStatus.pending;
    if (isLoading) return SyncStatus.loading;
    if (error != null) return hasData ? SyncStatus.offline : SyncStatus.failed;
    return SyncStatus.done;
  }

  SyncStatus _inspectorStatus(InspectorViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _scheduleStatus(MobileFoodInspectionScheduleViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _foodPermitStatus(FoodPermitViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _foodChecklistStatus(FoodChecklistViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _foodScheduleStatus(FoodInspectionScheduleViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tempFoodPermitStatus(TempFoodPermitViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tempFoodChecklistStatus(TempFoodChecklistViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tempFoodScheduleStatus(TempFoodInspectionScheduleViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tobaccoPermitStatus(TobaccoPermitViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tobaccoChecklistStatus(TobaccoChecklistViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  SyncStatus _tobaccoScheduleStatus(TobaccoInspectionScheduleViewModel vm) =>
      _vmStatus(isLoading: vm.isLoading, error: vm.error, hasData: vm.hasData);

  List<SyncTaskView> _syncTasks(
    MobileFoodPermitViewModel permitVM,
    MobileFoodChecklistViewModel checklistVM,
    InspectorViewModel inspectorVM,
    MobileFoodInspectionScheduleViewModel scheduleVM,
    FoodPermitViewModel foodPermitVM,
    FoodChecklistViewModel foodChecklistVM,
    FoodInspectionScheduleViewModel foodScheduleVM,
  ) {
    final foodStatus = _foodChecklistStatus(foodChecklistVM);
    final tempFoodPermitVM = _tempFoodPermitVM;
    final tempFoodChecklistVM = _tempFoodChecklistVM;
    final tempFoodScheduleVM = _tempFoodScheduleVM;
    final tempFoodStatus = _tempFoodChecklistStatus(tempFoodChecklistVM);
    final tobaccoPermitVM = _tobaccoPermitVM;
    final tobaccoChecklistVM = _tobaccoChecklistVM;
    final tobaccoScheduleVM = _tobaccoScheduleVM;
    final tobaccoStatus = _tobaccoChecklistStatus(tobaccoChecklistVM);
    final poolPermitVM = _poolPermitVM;
    final poolChecklistVM = _poolChecklistVM;
    final poolScheduleVM = _poolScheduleVM;
    final campPermitVM = _campPermitVM;
    final campChecklistVM = _campChecklistVM;
    final campScheduleVM = _campScheduleVM;
    final campChecklistStatus = _vmStatus(
      isLoading: campChecklistVM.isLoading,
      error: campChecklistVM.error,
      hasData: campChecklistVM.hasData,
    );
    final bodyArtPermitVM = _bodyArtPermitVM;
    final bodyArtChecklistVM = _bodyArtChecklistVM;
    final hotelPermitVM = _hotelPermitVM;
    final hotelChecklistVM = _hotelChecklistVM;
    final hotelScheduleVM = _hotelScheduleVM;
    final hotelChecklistStatus = _vmStatus(
      isLoading: hotelChecklistVM.isLoading,
      error: hotelChecklistVM.error,
      hasData: hotelChecklistVM.hasData,
    );
    final vacancyPermitVM = _vacancyPermitVM;
    final vacancyChecklistVM = _vacancyChecklistVM;
    final vacancyScheduleVM = _vacancyScheduleVM;
    final housingPermitVM = _housingPermitVM;
    final housingChecklistVM = _housingChecklistVM;
    final housingScheduleVM = _housingScheduleVM;
    final vacancyChecklistStatus = _vmStatus(
      isLoading: vacancyChecklistVM.isLoading,
      error: vacancyChecklistVM.error,
      hasData: vacancyChecklistVM.hasData,
    );
    final housingChecklistStatus = _vmStatus(
      isLoading: housingChecklistVM.isLoading,
      error: housingChecklistVM.error,
      hasData: housingChecklistVM.hasData,
    );
    final roomingPermitVM = _roomingPermitVM;
    final roomingChecklistVM = _roomingChecklistVM;
    final roomingScheduleVM = _roomingScheduleVM;
    final strPermitVM = _strPermitVM;
    final strChecklistVM = _strChecklistVM;
    final strScheduleVM = _strScheduleVM;
    final tanningPermitVM = _tanningPermitVM;
    final tanningChecklistVM = _tanningChecklistVM;
    final tanningScheduleVM = _tanningScheduleVM;
    final iceRinkPermitVM = _iceRinkPermitVM;
    final iceRinkChecklistVM = _iceRinkChecklistVM;
    final iceRinkChecklistStatus = _vmStatus(
      isLoading: iceRinkChecklistVM.isLoading,
      error: iceRinkChecklistVM.error,
      hasData: iceRinkChecklistVM.hasData,
    );
    final strChecklistStatus = _vmStatus(
      isLoading: strChecklistVM.isLoading,
      error: strChecklistVM.error,
      hasData: strChecklistVM.hasData,
    );
    final roomingChecklistStatus = _vmStatus(
      isLoading: roomingChecklistVM.isLoading,
      error: roomingChecklistVM.error,
      hasData: roomingChecklistVM.hasData,
    );
    final rodentDataVM = _rodentDataVM;
    final rodentStatus = _vmStatus(
      isLoading: rodentDataVM.isLoading,
      error: rodentDataVM.error,
      hasData: rodentDataVM.hasData,
    );
    return [
      SyncTaskView(
        label: 'Food Permits',
        icon: Icons.restaurant,
        status: _foodPermitStatus(foodPermitVM),
        count: foodPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Food Sections',
        icon: Icons.view_agenda_outlined,
        status: foodStatus,
        count: foodChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Food Section Parts',
        icon: Icons.segment,
        status: foodStatus,
        count: foodChecklistVM.partCount,
        unit: 'parts',
      ),
      SyncTaskView(
        label: 'Food Inspection Items',
        icon: Icons.checklist_rtl,
        status: foodStatus,
        count: foodChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Food Schedules',
        icon: Icons.event_note,
        status: _foodScheduleStatus(foodScheduleVM),
        // While paging, show how many have been downloaded so far.
        count: foodScheduleVM.isLoading && foodScheduleVM.fetchedCount > 0
            ? foodScheduleVM.fetchedCount
            : foodScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Temp Food Permits',
        icon: Icons.storefront_outlined,
        status: _tempFoodPermitStatus(tempFoodPermitVM),
        count: tempFoodPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Temp Food Sections',
        icon: Icons.view_agenda_outlined,
        status: tempFoodStatus,
        count: tempFoodChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Temp Food Section Parts',
        icon: Icons.segment,
        status: tempFoodStatus,
        count: tempFoodChecklistVM.partCount,
        unit: 'parts',
      ),
      SyncTaskView(
        label: 'Temp Food Inspection Items',
        icon: Icons.checklist_rtl,
        status: tempFoodStatus,
        count: tempFoodChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Temp Food Schedules',
        icon: Icons.event_note,
        status: _tempFoodScheduleStatus(tempFoodScheduleVM),
        // While paging, show how many have been downloaded so far.
        count: tempFoodScheduleVM.isLoading &&
                tempFoodScheduleVM.fetchedCount > 0
            ? tempFoodScheduleVM.fetchedCount
            : tempFoodScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Tobacco Permits',
        icon: Icons.smoke_free,
        status: _tobaccoPermitStatus(tobaccoPermitVM),
        count: tobaccoPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Tobacco Sections',
        icon: Icons.view_agenda_outlined,
        status: tobaccoStatus,
        count: tobaccoChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Tobacco Sub Sections',
        icon: Icons.segment,
        status: tobaccoStatus,
        count: tobaccoChecklistVM.subSectionCount,
        unit: 'sub sections',
      ),
      SyncTaskView(
        label: 'Tobacco Inspection Items',
        icon: Icons.checklist_rtl,
        status: tobaccoStatus,
        count: tobaccoChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Tobacco Schedules',
        icon: Icons.event_note,
        status: _tobaccoScheduleStatus(tobaccoScheduleVM),
        // While paging, show how many have been downloaded so far.
        count: tobaccoScheduleVM.isLoading && tobaccoScheduleVM.fetchedCount > 0
            ? tobaccoScheduleVM.fetchedCount
            : tobaccoScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Pool Permits',
        icon: Icons.pool,
        status: _vmStatus(
          isLoading: poolPermitVM.isLoading,
          error: poolPermitVM.error,
          hasData: poolPermitVM.hasData,
        ),
        count: poolPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Pool Inspection Items',
        icon: Icons.checklist_rtl,
        status: _vmStatus(
          isLoading: poolChecklistVM.isLoading,
          error: poolChecklistVM.error,
          hasData: poolChecklistVM.hasData,
        ),
        count: poolChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Pool Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: poolScheduleVM.isLoading,
          error: poolScheduleVM.error,
          hasData: poolScheduleVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: poolScheduleVM.isLoading && poolScheduleVM.fetchedCount > 0
            ? poolScheduleVM.fetchedCount
            : poolScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Camp Permits',
        icon: Icons.cabin_outlined,
        status: _vmStatus(
          isLoading: campPermitVM.isLoading,
          error: campPermitVM.error,
          hasData: campPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: campPermitVM.isLoading && campPermitVM.fetchedCount > 0
            ? campPermitVM.fetchedCount
            : campPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Camp Sections',
        icon: Icons.view_agenda_outlined,
        status: campChecklistStatus,
        count: campChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Camp Inspection Items',
        icon: Icons.checklist_rtl,
        status: campChecklistStatus,
        count: campChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Camp Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: campScheduleVM.isLoading,
          error: campScheduleVM.error,
          hasData: campScheduleVM.hasData,
        ),
        count: campScheduleVM.isLoading && campScheduleVM.fetchedCount > 0
            ? campScheduleVM.fetchedCount
            : campScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Body Art Permits',
        icon: Icons.brush_outlined,
        status: _vmStatus(
          isLoading: bodyArtPermitVM.isLoading,
          error: bodyArtPermitVM.error,
          hasData: bodyArtPermitVM.hasData,
        ),
        count: bodyArtPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Body Art Inspection Items',
        icon: Icons.checklist_rtl,
        status: _vmStatus(
          isLoading: bodyArtChecklistVM.isLoading,
          error: bodyArtChecklistVM.error,
          hasData: bodyArtChecklistVM.hasData,
        ),
        count: bodyArtChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Hotel Permits',
        icon: Icons.hotel_outlined,
        status: _vmStatus(
          isLoading: hotelPermitVM.isLoading,
          error: hotelPermitVM.error,
          hasData: hotelPermitVM.hasData,
        ),
        count: hotelPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Hotel Sections',
        icon: Icons.view_agenda_outlined,
        status: hotelChecklistStatus,
        count: hotelChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Hotel Inspection Items',
        icon: Icons.checklist_rtl,
        status: hotelChecklistStatus,
        count: hotelChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Hotel Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: hotelScheduleVM.isLoading,
          error: hotelScheduleVM.error,
          hasData: hotelScheduleVM.hasData,
        ),
        count: hotelScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Vacancy Permits',
        icon: Icons.apartment_outlined,
        status: _vmStatus(
          isLoading: vacancyPermitVM.isLoading,
          error: vacancyPermitVM.error,
          hasData: vacancyPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: vacancyPermitVM.isLoading && vacancyPermitVM.fetchedCount > 0
            ? vacancyPermitVM.fetchedCount
            : vacancyPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Vacancy Sections',
        icon: Icons.view_agenda_outlined,
        status: vacancyChecklistStatus,
        count: vacancyChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Vacancy Inspection Items',
        icon: Icons.checklist_rtl,
        status: vacancyChecklistStatus,
        count: vacancyChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Vacancy Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: vacancyScheduleVM.isLoading,
          error: vacancyScheduleVM.error,
          hasData: vacancyScheduleVM.hasData,
        ),
        count: vacancyScheduleVM.isLoading && vacancyScheduleVM.fetchedCount > 0
            ? vacancyScheduleVM.fetchedCount
            : vacancyScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Housing Permits',
        icon: Icons.apartment_outlined,
        status: _vmStatus(
          isLoading: housingPermitVM.isLoading,
          error: housingPermitVM.error,
          hasData: housingPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: housingPermitVM.isLoading && housingPermitVM.fetchedCount > 0
            ? housingPermitVM.fetchedCount
            : housingPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Housing Sections',
        icon: Icons.view_agenda_outlined,
        status: housingChecklistStatus,
        count: housingChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Housing Inspection Items',
        icon: Icons.checklist_rtl,
        status: housingChecklistStatus,
        count: housingChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Housing Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: housingScheduleVM.isLoading,
          error: housingScheduleVM.error,
          hasData: housingScheduleVM.hasData,
        ),
        count: housingScheduleVM.isLoading && housingScheduleVM.fetchedCount > 0
            ? housingScheduleVM.fetchedCount
            : housingScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Rooming Permits',
        icon: Icons.night_shelter_outlined,
        status: _vmStatus(
          isLoading: roomingPermitVM.isLoading,
          error: roomingPermitVM.error,
          hasData: roomingPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: roomingPermitVM.isLoading && roomingPermitVM.fetchedCount > 0
            ? roomingPermitVM.fetchedCount
            : roomingPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Rooming Sections',
        icon: Icons.view_agenda_outlined,
        status: roomingChecklistStatus,
        count: roomingChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Rooming Inspection Items',
        icon: Icons.checklist_rtl,
        status: roomingChecklistStatus,
        count: roomingChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Rooming Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: roomingScheduleVM.isLoading,
          error: roomingScheduleVM.error,
          hasData: roomingScheduleVM.hasData,
        ),
        count: roomingScheduleVM.isLoading && roomingScheduleVM.fetchedCount > 0
            ? roomingScheduleVM.fetchedCount
            : roomingScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Short Term Rental Permits',
        icon: Icons.holiday_village_outlined,
        status: _vmStatus(
          isLoading: strPermitVM.isLoading,
          error: strPermitVM.error,
          hasData: strPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: strPermitVM.isLoading && strPermitVM.fetchedCount > 0
            ? strPermitVM.fetchedCount
            : strPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Short Term Rental Sections',
        icon: Icons.view_agenda_outlined,
        status: strChecklistStatus,
        count: strChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Short Term Rental Inspection Items',
        icon: Icons.checklist_rtl,
        status: strChecklistStatus,
        count: strChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Short Term Rental Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: strScheduleVM.isLoading,
          error: strScheduleVM.error,
          hasData: strScheduleVM.hasData,
        ),
        count: strScheduleVM.isLoading && strScheduleVM.fetchedCount > 0
            ? strScheduleVM.fetchedCount
            : strScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Tanning Permits',
        icon: Icons.wb_sunny_outlined,
        status: _vmStatus(
          isLoading: tanningPermitVM.isLoading,
          error: tanningPermitVM.error,
          hasData: tanningPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: tanningPermitVM.isLoading && tanningPermitVM.fetchedCount > 0
            ? tanningPermitVM.fetchedCount
            : tanningPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Tanning Inspection Items',
        icon: Icons.checklist_rtl,
        status: _vmStatus(
          isLoading: tanningChecklistVM.isLoading,
          error: tanningChecklistVM.error,
          hasData: tanningChecklistVM.hasData,
        ),
        count: tanningChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Tanning Schedules',
        icon: Icons.event_note,
        status: _vmStatus(
          isLoading: tanningScheduleVM.isLoading,
          error: tanningScheduleVM.error,
          hasData: tanningScheduleVM.hasData,
        ),
        count: tanningScheduleVM.isLoading && tanningScheduleVM.fetchedCount > 0
            ? tanningScheduleVM.fetchedCount
            : tanningScheduleVM.totalCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Ice Rink Permits',
        icon: Icons.ice_skating_outlined,
        status: _vmStatus(
          isLoading: iceRinkPermitVM.isLoading,
          error: iceRinkPermitVM.error,
          hasData: iceRinkPermitVM.hasData,
        ),
        // While paging, show how many have been downloaded so far.
        count: iceRinkPermitVM.isLoading && iceRinkPermitVM.fetchedCount > 0
            ? iceRinkPermitVM.fetchedCount
            : iceRinkPermitVM.totalCount,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Ice Rink Sections',
        icon: Icons.view_agenda_outlined,
        status: iceRinkChecklistStatus,
        count: iceRinkChecklistVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Ice Rink Inspection Items',
        icon: Icons.checklist_rtl,
        status: iceRinkChecklistStatus,
        count: iceRinkChecklistVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Rodent Complaints',
        icon: Icons.pest_control_rodent_outlined,
        status: rodentStatus,
        count: rodentDataVM.complaintCount,
        unit: 'complaints',
      ),
      SyncTaskView(
        label: 'Rodent Schedules',
        icon: Icons.event_note,
        status: rodentStatus,
        count: rodentDataVM.scheduleCount,
        unit: 'schedules',
      ),
      SyncTaskView(
        label: 'Rodent Sections',
        icon: Icons.view_agenda_outlined,
        status: rodentStatus,
        count: rodentDataVM.sectionCount,
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Rodent Inspection Items',
        icon: Icons.checklist_rtl,
        status: rodentStatus,
        count: rodentDataVM.itemCount,
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Inspection Purposes',
        icon: Icons.fact_check_outlined,
        status: _vmStatus(
          isLoading: _purposeVM.isLoading,
          error: _purposeVM.error,
          hasData: _purposeVM.hasData,
        ),
        count: _purposeVM.totalCount,
        unit: 'purposes',
      ),
      SyncTaskView(
        label: 'Mobile Food Permits',
        icon: Icons.local_shipping_outlined,
        status: _permitStatus(permitVM),
        count: permitVM.permits.length,
        unit: 'permits',
      ),
      SyncTaskView(
        label: 'Sections',
        icon: Icons.view_agenda_outlined,
        status: checklistVM.statusOf(ChecklistTask.sections),
        count: checklistVM.countOf(ChecklistTask.sections),
        unit: 'sections',
      ),
      SyncTaskView(
        label: 'Section Parts',
        icon: Icons.segment,
        status: checklistVM.statusOf(ChecklistTask.sectionParts),
        count: checklistVM.countOf(ChecklistTask.sectionParts),
        unit: 'parts',
      ),
      SyncTaskView(
        label: 'Inspection Items',
        icon: Icons.checklist_rtl,
        status: checklistVM.statusOf(ChecklistTask.items),
        count: checklistVM.countOf(ChecklistTask.items),
        unit: 'items',
      ),
      SyncTaskView(
        label: 'Operation Types',
        icon: Icons.category_outlined,
        status: _opTypesStatus(),
        count: _opTypesVM.operationTypes.length,
        unit: 'types',
      ),
      SyncTaskView(
        label: 'Inspectors',
        icon: Icons.badge_outlined,
        status: _inspectorStatus(inspectorVM),
        count: inspectorVM.inspectors.length,
        unit: 'inspectors',
      ),
      SyncTaskView(
        label: 'Mobile Food Schedules',
        icon: Icons.event_note,
        status: _scheduleStatus(scheduleVM),
        count: scheduleVM.totalCount,
        unit: 'schedules',
      ),
    ];
  }

  // ---------------- Voice command handling ----------------

  /// Removes filler words so "please open food inspection",
  /// "can you open food inspection" etc. all become "open food inspection".
  String _cleanCommand(String text) {
    var t = text.toLowerCase().trim();
    t = t.replaceAll(
        RegExp(r'\b(show me|go to|take me to|open up|navigate to)\b'), 'open');
    const fillers = [
      'please',
      'can you',
      'could you',
      'would you',
      'kindly',
      'hey quincy',
      'for me',
      'the',
    ];
    for (final f in fillers) {
      t = t.replaceAll(RegExp('\\b$f\\b'), ' ');
    }
    // "temporary food" / "tempfood" / "temp. food" → "temp food"
    t = t
        .replaceAll(RegExp(r'\btemporary\b'), 'temp')
        .replaceAll(RegExp(r'\btemp\.?\s*food\b'), 'temp food');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// "food" said, but not "mobile food" / "temp food" → the plain Food section.
  bool _mentionsPlainFood(String cleaned) =>
      RegExp(r'\bfood\b').hasMatch(cleaned) &&
      !cleaned.contains('mobile food') &&
      !_mentionsTempFood(cleaned);

  /// "tobacco" said.
  bool _mentionsTobacco(String cleaned) =>
      RegExp(r'\btobacco\b').hasMatch(cleaned);

  /// "pool" / "swimming" said.
  bool _mentionsPool(String cleaned) =>
      RegExp(r'\b(pools?|swimming)\b').hasMatch(cleaned);

  /// "camp" / "camps" said.
  bool _mentionsCamp(String cleaned) =>
      RegExp(r'\bcamps?\b').hasMatch(cleaned);

  /// "body art" / "tattoo" / "piercing" said.
  bool _mentionsBodyArt(String cleaned) =>
      RegExp(r'\b(body ?art|tattoos?|piercings?)\b').hasMatch(cleaned);

  /// "hotel" / "motel" / "lodging" said.
  bool _mentionsHotel(String cleaned) =>
      RegExp(r'\b(hotels?|motels?|lodging)\b').hasMatch(cleaned);

  /// "vacancy" said.
  bool _mentionsVacancy(String cleaned) =>
      RegExp(r'\bvacanc(?:y|ies)\b').hasMatch(cleaned);

  /// "housing" / "housing" said.
  bool _mentionsHousing(String cleaned) =>
      RegExp(r'\bhousing\b').hasMatch(cleaned);

  /// "rooming" / "rooming house" said ("house" ≠ "housing").
  bool _mentionsRooming(String cleaned) =>
      RegExp(r'\brooming\b').hasMatch(cleaned);

  /// "ice rink" / "skating rink" said.
  bool _mentionsIceRink(String cleaned) =>
      RegExp(r'\b(ice[ -]?rinks?|skating rinks?)\b').hasMatch(cleaned);

  /// "tanning" / "tanning salon" said.
  bool _mentionsTanning(String cleaned) =>
      RegExp(r'\btanning\b').hasMatch(cleaned);

  /// "short term rental" / "short-term" / "STR" said.
  bool _mentionsStr(String cleaned) =>
      RegExp(r'\b(short[ -]?term|str)\b').hasMatch(cleaned);

  /// "rodent" / "rat" / "mice" said.
  bool _mentionsRodent(String cleaned) =>
      RegExp(r'\b(rodents?|rats?|mice|mouse)\b').hasMatch(cleaned);

  /// "temp food" / "temporary food" said (after [_cleanCommand]).
  bool _mentionsTempFood(String cleaned) => cleaned.contains('temp food');

  /// "question 4 OUT with R" said on the Dashboard: answers can only be
  /// given inside an open inspection, so explain how to get there.
  bool _isQuestionAnswer(String text) {
    if (!ItemAnswerVoiceParser.mentionsItem(text)) return false;
    final parsed = ItemAnswerVoiceParser.parse(text);
    return parsed != null &&
        (parsed.answers.isNotEmpty || parsed.comments.isNotEmpty);
  }

  Future<VoiceReply> _handleVoiceCommand(String text) async {
    final vm = context.read<DashboardViewModel>();
    final permitVM = context.read<MobileFoodPermitViewModel>();
    if (permitVM.permits.isEmpty) await permitVM.loadLocalPermits();
    if (_foodPermits.isEmpty) await _reloadFoodPermits();
    if (_tempFoodPermits.isEmpty) await _reloadTempFoodPermits();
    if (_tobaccoPermits.isEmpty) await _reloadTobaccoPermits();
    if (_poolPermits.isEmpty) await _reloadPoolPermits();
    if (!mounted) return const VoiceReply('');

    // 0) "Submit my inspection" conversation (runs before everything else,
    //    and keeps the follow-up answers: Mobile Food → business → date/time)
    final submit = await _submitFlow.handle(text);
    if (!mounted) return const VoiceReply('');
    if (submit != null) {
      _awaitingScheduleChoice = false;
      final id = submit.inspectionId;
      if (id != null) {
        return VoiceReply(
          submit.text,
          keepListening: false,
          afterSpeak: () async => _autoSubmitInspection(id),
        );
      }
      return VoiceReply(submit.text, keepListening: submit.keepListening);
    }

    final cleaned = _cleanCommand(text);

    // 0.2) Schedules: "food schedules", "mobile food schedule",
    //      or just "schedules" → "Food or Mobile Food?"
    final scheduleReply = _scheduleCommand(cleaned);
    if (scheduleReply != null) return scheduleReply;

    // 0.5) Question answers belong to the inspection screen
    if (_isQuestionAnswer(text)) {
      return const VoiceReply(
        'To answer questions, open an inspection first. Say open incomplete, '
        'or say a business name to start a new one. Then tap AI Guide on the '
        'inspection screen and say, for example, question 4 OUT with R.',
      );
    }

    // 0.610) Ice Rink: "ice rink new", "ice rink incomplete",
    //        "ice rink Example Ice Arena"
    if (_mentionsIceRink(cleaned)) {
      final iceRinkReply = _iceRinkCommand(cleaned);
      if (iceRinkReply != null) return iceRinkReply;
    }

    // 0.611) Tanning: "tanning new", "tanning incomplete",
    //        "tanning Bronze Ambition"
    if (_mentionsTanning(cleaned)) {
      final tanningReply = _tanningCommand(cleaned);
      if (tanningReply != null) return tanningReply;
    }

    // 0.612) Short Term Rental: "short term rental new",
    //        "short term rental incomplete", "short term rental 38 Kent Street"
    if (_mentionsStr(cleaned)) {
      final strReply = _strCommand(cleaned);
      if (strReply != null) return strReply;
    }

    // 0.615) Rooming: "rooming new", "rooming incomplete",
    //        "rooming Quincy Neighborhood Housing" (before Housing, so a
    //        name with "Housing" in it stays Rooming)
    if (_mentionsRooming(cleaned)) {
      final roomingReply = _roomingCommand(cleaned);
      if (roomingReply != null) return roomingReply;
    }

    // 0.62) Vacancy: "vacancy new", "vacancy incomplete",
    //       "vacancy 54 Winter Street"
    if (_mentionsVacancy(cleaned)) {
      final vacancyReply = _vacancyCommand(cleaned);
      if (vacancyReply != null) return vacancyReply;
    }

    // 0.61) Rodent: "rodent new", "rodent incomplete"
    if (_mentionsRodent(cleaned)) {
      final rodentReply = _rodentCommand(cleaned);
      if (rodentReply != null) return rodentReply;
    }

    // 0.62) Housing: "housing new", "housing incomplete",
    //       "housing 54 Winter Street"
    if (_mentionsHousing(cleaned)) {
      final housingReply = _housingCommand(cleaned);
      if (housingReply != null) return housingReply;
    }

    // 0.63) Hotel: "hotel new", "hotel incomplete", "hotel Harbor Inn"
    if (_mentionsHotel(cleaned)) {
      final hotelReply = _hotelCommand(cleaned);
      if (hotelReply != null) return hotelReply;
    }

    // 0.64) Body Art: "body art new", "body art incomplete",
    //       "tattoo Empire Tattoo"
    if (_mentionsBodyArt(cleaned)) {
      final bodyArtReply = _bodyArtCommand(cleaned);
      if (bodyArtReply != null) return bodyArtReply;
    }

    // 0.65) Camp: "camp new", "camp incomplete", "camp Sunny Pines"
    if (_mentionsCamp(cleaned)) {
      final campReply = _campCommand(cleaned);
      if (campReply != null) return campReply;
    }

    // 0.7) Pool: "pool new", "pool incomplete", "pool Lincoln Hancock"
    if (_mentionsPool(cleaned)) {
      final poolReply = _poolCommand(cleaned);
      if (poolReply != null) return poolReply;
    }

    // 0.8) Food business name ("open food Pizza Palace", or a full Food
    //      business name that is not also a Mobile Food business)
    final plainFood = _mentionsPlainFood(cleaned);
    final foodFull = _findFoodBusinesses(cleaned, allowPartial: false);
    final mobileFull =
        _findBusinesses(cleaned, permitVM.permits, allowPartial: false);

    // 0.6) Tobacco: "tobacco new", "tobacco incomplete",
    //      "tobacco Franklin St BP", or a full Tobacco business name that
    //      is not also a Food / Temp Food / Mobile Food business.
    final tobacco = _mentionsTobacco(cleaned);
    final tobaccoFull = _findTobaccoBusinesses(cleaned, allowPartial: false);
    if (tobacco ||
        (tobaccoFull.isNotEmpty &&
            foodFull.isEmpty &&
            mobileFull.isEmpty &&
            _findTempFoodBusinesses(cleaned, allowPartial: false).isEmpty)) {
      final tobaccoReply = _tobaccoCommand(cleaned, allowPartial: tobacco);
      if (tobaccoReply != null) return tobaccoReply;
    }

    // 0.7) Temporary Food: "temp food new", "temp food incomplete",
    //      "temp food Sunny Tacos", or a full Temp Food business name that
    //      is not also a Food / Mobile Food business.
    final tempFood = _mentionsTempFood(cleaned);
    final tempFull = _findTempFoodBusinesses(cleaned, allowPartial: false);
    if (tempFood ||
        (tempFull.isNotEmpty && foodFull.isEmpty && mobileFull.isEmpty)) {
      final tempReply = _tempFoodCommand(cleaned, allowPartial: tempFood);
      if (tempReply != null) return tempReply;
    }

    if (plainFood || (foodFull.isNotEmpty && mobileFull.isEmpty)) {
      final foodReply =
          _tryFoodBusinessCommand(cleaned, allowPartial: plainFood);
      if (foodReply != null) return foodReply;
    }

    // 1) Conversation: follow-up questions, business names (even
    //    misspelled / mispronounced), counts, PDF …
    final brainReply = await _brain.handle(text);
    if (!mounted) return const VoiceReply('');
    if (brainReply != null) {
      return VoiceReply(
        brainReply.text,
        keepListening: brainReply.keepListening,
        afterSpeak: brainReply.afterSpeak,
      );
    }

    // 1.5) Places → Google Maps ("where is Central Park",
    //      "directions to the airport", "nearest gas station")
    final mapIntent = GeneralAssistant.detectMapIntent(text);
    if (mapIntent != null &&
        !_isAppTarget(mapIntent.place, permitVM.permits, vm.menu)) {
      return _openMapReply(mapIntent);
    }

    // 1.6) General questions ("what's the latest news") go to the AI before
    //      the menu parser, so a word like "food" doesn't open a menu.
    if (_general.isConfigured &&
        GeneralAssistant.looksLikeGeneralQuestion(text) &&
        !_isAppTarget(text, permitVM.permits, vm.menu, checkMenu: false)) {
      return _askGeneral(text);
    }

    final cmd = VoiceCommandParser.parse(
      cleaned,
      vm.menu,
      currentInspection: vm.expandedInspection,
      currentCategory: vm.expandedCategory,
    );

    // 2) Mobile Food business name spoken?
    //    ("Rolling Bites", "open mobile food new Rolling Bites")
    final mentionsMobileFood = cleaned.contains('mobile food');
    final businessReply = _tryBusinessCommand(
      cleaned,
      permitVM.permits,
      allowPartial: cmd.action == VoiceAction.unknown || mentionsMobileFood,
    );
    if (businessReply != null) return businessReply;

    // 2.5) Partial Food / Temp Food business name ("pizza") when nothing
    //      else matched
    if (cmd.action == VoiceAction.unknown && !mentionsMobileFood) {
      final foodReply = _tryFoodBusinessCommand(cleaned, allowPartial: true);
      if (foodReply != null) return foodReply;
      final tempReply =
          _tryTempFoodBusinessCommand(cleaned, allowPartial: true);
      if (tempReply != null) return tempReply;
      final tobaccoReply =
          _tryTobaccoBusinessCommand(cleaned, allowPartial: true);
      if (tobaccoReply != null) return tobaccoReply;
    }

    // 3) "mobile food incomplete" / "mobile food new" the menu parser missed
    if (cmd.action == VoiceAction.unknown &&
        mentionsMobileFood &&
        cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Mobile Food inspections.',
        keepListening: false,
        afterSpeak: () async => _openIncompleteList(),
      );
    }
    if (cmd.action == VoiceAction.unknown &&
        mentionsMobileFood &&
        RegExp(r'\bnew\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Mobile Food permits. Pick a business to start the inspection.',
        keepListening: false,
        afterSpeak: () async => _openPermitList(),
      );
    }

    // 3.2) "food incomplete" / "open incomplete food inspections"
    if (cmd.action == VoiceAction.unknown &&
        plainFood &&
        cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Food inspections.',
        keepListening: false,
        afterSpeak: () async => _openFoodIncompleteList(),
      );
    }

    // 3.3) "food new" / "open food permits" / "new food inspection"
    if (cmd.action == VoiceAction.unknown &&
        plainFood &&
        RegExp(r'\b(new|permits?)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Food permits. Pick a business, '
        'or tell me the business name.',
        keepListening: false,
        afterSpeak: () async => _openFoodPermitList(),
      );
    }

    // 4) Normal menu commands
    switch (cmd.action) {
      case VoiceAction.help:
        return const VoiceReply(
          'You can say: open incomplete, open new, food new, food incomplete, '
          'food schedules, temp food new, temp food incomplete, '
          'temp food schedules, tobacco new, tobacco incomplete, '
          'tobacco schedules, pool new, pool incomplete, pool schedules, '
          'camp new, camp incomplete, camp schedules, '
          'hotel new, hotel incomplete, hotel schedules, '
          'vacancy new, vacancy incomplete, vacancy schedules, '
          'housing new, housing incomplete, housing schedules, '
          'rooming new, rooming incomplete, rooming schedules, '
          'short term rental new, short term rental incomplete, '
          'short term rental schedules, '
          'tanning new, tanning incomplete, tanning schedules, '
          'ice rink new, ice rink incomplete, '
          'rodent new, rodent incomplete, rodent schedules, '
          'mobile food schedules, or a business name, '
          'for example food Pizza Palace. '
          'Say submit my inspection to send an incomplete inspection to the '
          'server. Ask how many IN, OUT, not observed, not applicable, '
          'corrected on site or repeat items an inspection has. Say open the '
          'PDF, or list incomplete inspections. Inside an inspection you can '
          'say question 1 IN, or question 4 OUT with R. You can also ask me '
          'anything, like the latest news or the weather, or say where is, '
          'or directions to, a place to open it in Maps. Say close to '
          'collapse the list, or logout to sign out.',
        );

      case VoiceAction.collapse:
        _collapseAllTiles();
        vm.collapseAll();
        return const VoiceReply('Okay, I closed the list.');

      case VoiceAction.logout:
        return VoiceReply(
          'Logging you out. Goodbye!',
          keepListening: false,
          afterSpeak: _performLogout,
        );

      case VoiceAction.stop:
        return VoiceReply(
          'Okay. Tap the AI Guide button whenever you need me.',
          keepListening: false,
          afterSpeak: _voiceVM.closePanel,
        );

      case VoiceAction.needCategory:
        final inspection = cmd.inspection!;
        await _autoOpen(inspection);
        return VoiceReply(
          'Which one? ${_joinOptions(inspection.categories.map((c) => c.title))}',
        );

      case VoiceAction.open:
        final inspection = cmd.inspection!;
        await _autoOpen(inspection, category: cmd.category);

        if (cmd.sub != null) {
          // Ice Rink → New / Incomplete (no schedules)
          if (_isIceRinkTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _iceRinkSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openIceRinkFor(sub);
              },
            );
          }

          // Tanning → New / Incomplete / Schedule
          if (_isTanningTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _tanningSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openTanningFor(sub);
              },
            );
          }

          // Short Term Rental → New / Incomplete / Schedule
          if (_isStrTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _strSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openStrFor(sub);
              },
            );
          }

          // Rooming → New / Incomplete / Schedule
          if (_isRoomingTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _roomingSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openRoomingFor(sub);
              },
            );
          }

          // Rodent → New / Incomplete / Schedule
          if (_isRodentTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _rodentSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openRodentFor(sub);
              },
            );
          }

          // Housing → New / Incomplete / Schedule
          if (_isHousingTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _housingSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openHousingFor(sub);
              },
            );
          }

          // Vacancy → New / Incomplete / Schedule
          if (_isVacancyTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _vacancySayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openVacancyFor(sub);
              },
            );
          }

          // Hotel → New / Incomplete / Schedule
          if (_isHotelTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _hotelSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openHotelFor(sub);
              },
            );
          }

          // Nursing → Body Art → New / Incomplete
          if (_isBodyArtTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _bodyArtSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openBodyArtFor(sub);
              },
            );
          }

          // Nursing → Camp → New / Incomplete / Schedule
          if (_isCampTarget(inspection, cmd.category, cmd.sub!)) {
            final sub = cmd.sub!;
            return VoiceReply(
              _campSayFor(sub),
              keepListening: false,
              afterSpeak: () async {
                await _stopDashboardVoice();
                _openCampFor(sub);
              },
            );
          }

          // Schedule → Food or Mobile Food schedules, by menu section
          if (_isSchedule(cmd.sub!)) {
            return _scheduleReply(_scheduleKindFor(inspection, cmd.category));
          }

          // Pool → Incomplete opens the saved Pool inspections
          if (_isPoolIncomplete(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening your incomplete Pool inspections.',
              keepListening: false,
              afterSpeak: () async => _openPoolIncompleteList(),
            );
          }

          // Pool → New opens the pool permit list
          if (_isPoolPermits(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening Pool permits. Pick a pool, or tell me its name.',
              keepListening: false,
              afterSpeak: () async => _openPoolPermitList(),
            );
          }

          // Tobacco → Incomplete opens the saved Tobacco inspections
          if (_isTobaccoIncomplete(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening your incomplete Tobacco inspections.',
              keepListening: false,
              afterSpeak: () async => _openTobaccoIncompleteList(),
            );
          }

          // Tobacco → New opens the tobacco permit list
          if (_isTobaccoPermits(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening Tobacco permits. Pick a business, '
              'or tell me the business name.',
              keepListening: false,
              afterSpeak: () async => _openTobaccoPermitList(),
            );
          }

          // Temp Food → Incomplete opens the saved Temp Food inspections
          if (_isTempFoodIncomplete(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening your incomplete Temporary Food inspections.',
              keepListening: false,
              afterSpeak: () async => _openTempFoodIncompleteList(),
            );
          }

          // Temp Food → New opens the temp food permit list
          if (_isTempFoodPermits(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening Temporary Food permits. Pick a business, '
              'or tell me the business name.',
              keepListening: false,
              afterSpeak: () async => _openTempFoodPermitList(),
            );
          }

          // Mobile Food → New goes straight to the permit list
          if (_isMobileFoodNew(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening Mobile Food permits. Pick a business, '
              'or tell me the business name.',
              keepListening: false,
              afterSpeak: () async => _openPermitList(),
            );
          }

          // Mobile Food → Incomplete opens the saved inspections
          if (_isMobileFoodIncomplete(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening your incomplete Mobile Food inspections.',
              keepListening: false,
              afterSpeak: () async => _openIncompleteList(),
            );
          }

          // Food → Incomplete opens the saved Food inspections
          if (_isFoodIncomplete(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening your incomplete Food inspections.',
              keepListening: false,
              afterSpeak: () async => _openFoodIncompleteList(),
            );
          }

          // Food → New opens the food permit list
          if (_isFoodPermits(inspection, cmd.category, cmd.sub!)) {
            return VoiceReply(
              'Opening Food permits. Pick a business, '
              'or tell me the business name.',
              keepListening: false,
              afterSpeak: () async => _openFoodPermitList(),
            );
          }

          final path = [
            inspection.title,
            if (cmd.category != null) cmd.category!.title,
            cmd.sub!.title,
          ].join(', ');
          return VoiceReply(
            'Opening $path.',
            keepListening: false,
            afterSpeak: () async =>
                _onSubCategoryTap(inspection, cmd.category, cmd.sub!),
          );
        }

        if (cmd.category != null) {
          return VoiceReply(
            '${cmd.category!.title} is open. Say '
            '${_joinOptions(cmd.category!.subCategories.map((s) => s.title))}.',
          );
        }

        if (inspection.hasCategories) {
          return VoiceReply(
            '${inspection.title} is open. Which one: '
            '${_joinOptions(inspection.categories.map((c) => c.title))}?',
          );
        }

        return VoiceReply(
          '${inspection.title} is open. Say '
          '${_joinOptions(inspection.subCategories.map((s) => s.title))}.',
        );

      case VoiceAction.unknown:
        // Not an app command → answer it like a normal assistant
        if (_general.isConfigured) return _askGeneral(text);
        return const VoiceReply(
          "Sorry, I didn't get that. You can say food new, food incomplete, "
          'food schedules, temp food new, temp food incomplete, '
          'tobacco new, tobacco incomplete, '
          'open incomplete, say a business name, '
          'say submit my inspection, '
          'or ask how many items are out of compliance.',
        );
    }
  }

  // ---------------- Schedules (voice) ----------------

  static final RegExp _scheduleWord = RegExp(r'\bschedul\w*');

  /// Handles "food schedules", "mobile food schedule", "open my schedules"
  /// "temp food schedules" and the answer to "Food, Temporary Food or
  /// Mobile Food?".
  VoiceReply? _scheduleCommand(String cleaned) {
    final saysSchedule = _scheduleWord.hasMatch(cleaned);

    if (_awaitingScheduleChoice) {
      _awaitingScheduleChoice = false;
      if (_mentionsRodent(cleaned)) {
        return _scheduleReply(_ScheduleKind.rodent);
      }
      if (_mentionsTanning(cleaned)) {
        return _scheduleReply(_ScheduleKind.tanning);
      }
      if (_mentionsStr(cleaned)) {
        return _scheduleReply(_ScheduleKind.shortTermRental);
      }
      if (_mentionsRooming(cleaned)) {
        return _scheduleReply(_ScheduleKind.rooming);
      }
      if (_mentionsHousing(cleaned)) {
        return _scheduleReply(_ScheduleKind.housing);
      }
      if (_mentionsVacancy(cleaned)) {
        return _scheduleReply(_ScheduleKind.vacancy);
      }
      if (_mentionsHotel(cleaned)) {
        return _scheduleReply(_ScheduleKind.hotel);
      }
      if (_mentionsCamp(cleaned)) {
        return _scheduleReply(_ScheduleKind.camp);
      }
      if (_mentionsPool(cleaned)) {
        return _scheduleReply(_ScheduleKind.pool);
      }
      if (_mentionsTobacco(cleaned)) {
        return _scheduleReply(_ScheduleKind.tobacco);
      }
      if (_mentionsTempFood(cleaned) || RegExp(r'\btemp\b').hasMatch(cleaned)) {
        return _scheduleReply(_ScheduleKind.tempFood);
      }
      if (cleaned.contains('mobile')) {
        return _scheduleReply(_ScheduleKind.mobileFood);
      }
      if (RegExp(r'\bfood\b').hasMatch(cleaned)) {
        return _scheduleReply(_ScheduleKind.food);
      }
      // Not an answer → treat it as a normal command below.
    }

    if (!saysSchedule) return null;

    if (_mentionsRodent(cleaned)) {
      return _scheduleReply(_ScheduleKind.rodent);
    }

    if (_mentionsTanning(cleaned)) {
      return _scheduleReply(_ScheduleKind.tanning);
    }

    if (_mentionsStr(cleaned)) {
      return _scheduleReply(_ScheduleKind.shortTermRental);
    }

    if (_mentionsRooming(cleaned)) {
      return _scheduleReply(_ScheduleKind.rooming);
    }

    if (_mentionsHousing(cleaned)) {
      return _scheduleReply(_ScheduleKind.housing);
    }

    if (_mentionsVacancy(cleaned)) {
      return _scheduleReply(_ScheduleKind.vacancy);
    }

    if (_mentionsHotel(cleaned)) {
      return _scheduleReply(_ScheduleKind.hotel);
    }

    if (_mentionsCamp(cleaned)) {
      return _scheduleReply(_ScheduleKind.camp);
    }

    if (_mentionsPool(cleaned)) {
      return _scheduleReply(_ScheduleKind.pool);
    }

    if (_mentionsTobacco(cleaned)) {
      return _scheduleReply(_ScheduleKind.tobacco);
    }

    if (_mentionsTempFood(cleaned) || RegExp(r'\btemp\b').hasMatch(cleaned)) {
      return _scheduleReply(_ScheduleKind.tempFood);
    }
    if (cleaned.contains('mobile')) {
      return _scheduleReply(_ScheduleKind.mobileFood);
    }
    if (RegExp(r'\bfood\b').hasMatch(cleaned)) {
      return _scheduleReply(_ScheduleKind.food);
    }

    _awaitingScheduleChoice = true;
    return const VoiceReply(
        'Which schedules would you like, Food, Temporary Food, '
        'Mobile Food, Tobacco, Pool, Camp, Hotel, Vacancy, Housing, '
        'Rooming, Short Term Rental, Tanning or Rodent?');
  }

  VoiceReply _scheduleReply(_ScheduleKind kind) {
    _awaitingScheduleChoice = false;
    if (kind == _ScheduleKind.food) {
      final n = _foodScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Food inspection schedules.'
            : 'Opening your Food inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openFoodScheduleList(),
      );
    }
    if (kind == _ScheduleKind.vacancy) {
      final n = _vacancyScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Vacancy inspection schedules.'
            : 'Opening your Vacancy inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openVacancyScheduleList(),
      );
    }
    if (kind == _ScheduleKind.rodent) {
      final n = _rodentDataVM.scheduleCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Rodent inspection schedules.'
            : 'Opening your Rodent inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openRodentScheduleList(),
      );
    }
    if (kind == _ScheduleKind.tanning) {
      final n = _tanningScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Tanning inspection schedules.'
            : 'Opening your Tanning inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openTanningScheduleList(),
      );
    }
    if (kind == _ScheduleKind.shortTermRental) {
      final n = _strScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Short Term Rental inspection schedules.'
            : 'Opening your Short Term Rental inspection schedules. '
                'You have $n.',
        keepListening: false,
        afterSpeak: () async => _openStrScheduleList(),
      );
    }
    if (kind == _ScheduleKind.rooming) {
      final n = _roomingScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Rooming House inspection schedules.'
            : 'Opening your Rooming House inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openRoomingScheduleList(),
      );
    }
    if (kind == _ScheduleKind.housing) {
      final n = _housingScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Housing inspection schedules.'
            : 'Opening your Housing inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openHousingScheduleList(),
      );
    }
    if (kind == _ScheduleKind.hotel) {
      final n = _hotelScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Hotel inspection schedules.'
            : 'Opening your Hotel inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openHotelScheduleList(),
      );
    }
    if (kind == _ScheduleKind.camp) {
      final n = _campScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Camp inspection schedules.'
            : 'Opening your Camp inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openCampScheduleList(),
      );
    }
    if (kind == _ScheduleKind.pool) {
      final n = _poolScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Pool inspection schedules.'
            : 'Opening your Pool inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openPoolScheduleList(),
      );
    }
    if (kind == _ScheduleKind.tobacco) {
      final n = _tobaccoScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Tobacco inspection schedules.'
            : 'Opening your Tobacco inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openTobaccoScheduleList(),
      );
    }
    if (kind == _ScheduleKind.tempFood) {
      final n = _tempFoodScheduleVM.totalCount;
      return VoiceReply(
        n == 0
            ? 'Opening your Temporary Food inspection schedules.'
            : 'Opening your Temporary Food inspection schedules. You have $n.',
        keepListening: false,
        afterSpeak: () async => _openTempFoodScheduleList(),
      );
    }
    return VoiceReply(
      'Opening your Mobile Food inspection schedules.',
      keepListening: false,
      afterSpeak: () async => _openScheduleList(),
    );
  }

  // ---------------- Outside the app: questions & maps ----------------

  static final RegExp _appWords = RegExp(
    r'\b(?:inspections?|permits?|incomplete|pdf|submit|log ?out|dashboard|'
    r'checklist|questions? \d|items? \d|operation types?|inspectors?|'
    r'schedules?|'
    r'mobile food|temp(?:orary)? food|tobacco|camps?|hotels?|motels?|vacanc(?:y|ies)|housing|rooming|short[ -]?term|rentals?|tanning|ice[ -]?rinks?|rodents?|my (?:business|report|form)|out of compliance|'
    r'not observed|not applicable|corrected on site|repeat items?|'
    r'how many items)\b',
    caseSensitive: false,
  );

  /// True when the words are about something inside the app (a menu, a
  /// business, an inspection), so they must not go to Maps or the AI.
  /// [checkMenu] is off for questions, so "latest food safety news" isn't
  /// mistaken for the Food menu.
  bool _isAppTarget(
    String words,
    List<MobileFoodPermitModel> permits,
    List<InspectionMenu> menu, {
    bool checkMenu = true,
  }) {
    if (_appWords.hasMatch(words)) return true;
    final w = _normalize(words);
    if (w.isEmpty) return false;
    for (final m in checkMenu ? menu : const <InspectionMenu>[]) {
      final title = _normalize(m.title);
      if (title.isNotEmpty && (w == title || w.contains(' $title ') ||
          w.startsWith('$title ') || w.endsWith(' $title'))) {
        return true;
      }
    }
    return _findBusinesses(words, permits, allowPartial: false).isNotEmpty ||
        _findFoodBusinesses(words, allowPartial: false).isNotEmpty ||
        _findTempFoodBusinesses(words, allowPartial: false).isNotEmpty ||
        _findTobaccoBusinesses(words, allowPartial: false).isNotEmpty ||
        _matchByName(words, _campPermits, _campName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _hotelPermits, _hotelName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _vacancyPermits, _vacancyName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _housingPermits, _housingName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _roomingPermits, _roomingName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _strPermits, _strName, allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _tanningPermits, _tanningName,
                allowPartial: false)
            .isNotEmpty ||
        _matchByName(words, _iceRinkPermits, _iceRinkName,
                allowPartial: false)
            .isNotEmpty;
  }

  VoiceReply _openMapReply(MapIntent m) {
    final say = m.place.isEmpty
        ? 'Opening Maps.'
        : m.directions
            ? 'Getting directions to ${m.place}.'
            : 'Opening ${m.place} in Maps.';
    return VoiceReply(
      say,
      keepListening: false,
      afterSpeak: () async {
        await _stopDashboardVoice();
        final ok = await GeneralAssistant.openMap(m);
        if (!ok && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not open Maps.')),
          );
        }
      },
    );
  }

  Future<VoiceReply> _askGeneral(String text) async {
    final reply = await _general.ask(text);
    if (!mounted) return const VoiceReply('');
    final map = reply.map;
    if (map != null) {
      return VoiceReply(
        reply.text,
        keepListening: false,
        afterSpeak: () async {
          await _stopDashboardVoice();
          await GeneralAssistant.openMap(map);
        },
      );
    }
    return VoiceReply(reply.text);
  }

  String _joinOptions(Iterable<String> items) {
    final list = items.toList();
    if (list.length <= 1) return list.join();
    return '${list.sublist(0, list.length - 1).join(', ')} or ${list.last}';
  }

  // ---------------- Business name matching ----------------

  String _normalize(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
      .replaceAll(RegExp(r'\bthe\b'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Returns the items whose name was spoken (Mobile Food or Food permits).
  /// - Full name inside the command always matches.
  /// - Partial name ("rolling bites") matches only when [allowPartial] is true,
  ///   so normal menu commands like "open food inspection" aren't hijacked.
  List<T> _matchByName<T>(
    String command,
    List<T> items,
    String Function(T) nameOf, {
    required bool allowPartial,
  }) {
    final cmd = _normalize(command);
    if (cmd.isEmpty || items.isEmpty) return const [];

    // 1. Full business name contained in the command
    final full = items.where((p) {
      final name = _normalize(nameOf(p));
      return name.length >= 3 &&
          RegExp('\\b${RegExp.escape(name)}\\b').hasMatch(cmd);
    }).toList();
    if (full.isNotEmpty) {
      final longest = full
          .map((p) => _normalize(nameOf(p)).length)
          .reduce((a, b) => a > b ? a : b);
      return full.where((p) => _normalize(nameOf(p)).length == longest).toList();
    }

    if (!allowPartial) return const [];

    // 2. Remaining spoken words all appear in the business name
    final tokens = cmd
        .split(' ')
        .where((w) => w.isNotEmpty && !_businessStopWords.contains(w))
        .toList();
    if (tokens.isEmpty || tokens.join().length < 3) return const [];

    return items.where((p) {
      final words = _normalize(nameOf(p)).split(' ');
      return tokens.every((t) => words.any((w) => w.startsWith(t)));
    }).toList();
  }

  List<MobileFoodPermitModel> _findBusinesses(
    String command,
    List<MobileFoodPermitModel> permits, {
    required bool allowPartial,
  }) =>
      _matchByName(command, permits, (p) => p.businessName,
          allowPartial: allowPartial);

  String _foodName(FoodPermitModel p) => p.businessName ?? '';

  String _foodPermitNo(FoodPermitModel p) => (p.permitNumber ?? '').toString();

  List<FoodPermitModel> _findFoodBusinesses(
    String command, {
    required bool allowPartial,
  }) =>
      _matchByName(command, _foodPermits, _foodName,
          allowPartial: allowPartial);

  String _tempFoodName(TempFoodPermitModel p) => p.businessName ?? '';

  String _tempFoodPermitNo(TempFoodPermitModel p) =>
      (p.permitNumber ?? '').toString();

  List<TempFoodPermitModel> _findTempFoodBusinesses(
    String command, {
    required bool allowPartial,
  }) =>
      _matchByName(command, _tempFoodPermits, _tempFoodName,
          allowPartial: allowPartial);

  String _tobaccoName(TobaccoPermitModel p) => p.businessName ?? '';

  List<TobaccoPermitModel> _findTobaccoBusinesses(
    String command, {
    required bool allowPartial,
  }) =>
      _matchByName(command, _tobaccoPermits, _tobaccoName,
          allowPartial: allowPartial);

  /// Tobacco version: opens the Tobacco permit list on the spoken business.
  VoiceReply? _tryTobaccoBusinessCommand(
    String cleaned, {
    required bool allowPartial,
  }) {
    if (_tobaccoPermits.isEmpty) return null;

    final matches = _findTobaccoBusinesses(cleaned, allowPartial: allowPartial);
    if (matches.isEmpty) return null;

    if (matches.length == 1) {
      final p = matches.first;
      final name = _tobaccoName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Tobacco business $name'
        '${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openTobaccoPermitList(query: name, permitId: p.id),
      );
    }

    final spoken = _spokenName(cleaned);
    return VoiceReply(
      'I found ${matches.length} Tobacco businesses matching $spoken. '
      'Showing them now.',
      keepListening: false,
      afterSpeak: () async => _openTobaccoPermitList(query: spoken),
    );
  }

  /// "tobacco incomplete" / "tobacco <business>" / "tobacco new".
  /// Returns null for just "tobacco" so the menu parser can open the menu.
  VoiceReply? _tobaccoCommand(String cleaned, {required bool allowPartial}) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Tobacco inspections.',
        keepListening: false,
        afterSpeak: () async => _openTobaccoIncompleteList(),
      );
    }
    final business =
        _tryTobaccoBusinessCommand(cleaned, allowPartial: allowPartial);
    if (business != null) return business;
    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Tobacco permits. Pick a business, '
        'or tell me the business name.',
        keepListening: false,
        afterSpeak: () async => _openTobaccoPermitList(),
      );
    }
    return null;
  }

  String _poolName(PoolPermitModel p) => p.businessName ?? '';

  /// "pool incomplete" / "pool <name>" / "pool new".
  /// Returns null for just "pool" so the menu parser can open the menu.
  VoiceReply? _poolCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Pool inspections.',
        keepListening: false,
        afterSpeak: () async => _openPoolIncompleteList(),
      );
    }

    final matches =
        _matchByName(cleaned, _poolPermits, _poolName, allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _poolName(p);
      return VoiceReply(
        'Opening Pool $name. Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async => _openPoolPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} pools matching $spoken. Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openPoolPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Pool permits. Pick a pool, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openPoolPermitList(),
      );
    }
    return null;
  }

  String _campName(CampPermitModel p) => p.campName ?? '';

  /// "camp incomplete" / "camp <name>" / "camp new".
  /// Returns null for just "camp" so the menu parser can open the menu.
  VoiceReply? _campCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Camp inspections.',
        keepListening: false,
        afterSpeak: () async => _openCampIncompleteList(),
      );
    }

    final matches =
        _matchByName(cleaned, _campPermits, _campName, allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _campName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Camp $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async => _openCampPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} camps matching $spoken. Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openCampPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Camp permits. Pick a camp, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openCampPermitList(),
      );
    }
    return null;
  }

  String _hotelName(HotelPermitModel p) => p.establishmentName ?? '';

  /// "hotel incomplete" / "hotel <establishment>" / "hotel new".
  /// Returns null for just "hotel" so the menu parser can open the menu.
  VoiceReply? _hotelCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Hotel inspections.',
        keepListening: false,
        afterSpeak: () async => _openHotelIncompleteList(),
      );
    }

    final matches =
        _matchByName(cleaned, _hotelPermits, _hotelName, allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _hotelName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Hotel $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openHotelPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} hotels matching $spoken. Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openHotelPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Hotel permits. Pick an establishment, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openHotelPermitList(),
      );
    }
    return null;
  }

  /// Spoken name of a Vacancy permit: the rental address (else the owner).
  String _vacancyName(VacancyPermitModel p) => p.title;

  /// "vacancy incomplete" / "vacancy <address or owner>" / "vacancy new".
  /// Returns null for just "vacancy" so the menu parser can open the menu.
  VoiceReply? _vacancyCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Vacancy inspections.',
        keepListening: false,
        afterSpeak: () async => _openVacancyIncompleteList(),
      );
    }

    final byAddress = _matchByName(
        cleaned, _vacancyPermits, _vacancyName, allowPartial: true);
    final matches = byAddress.isNotEmpty
        ? byAddress
        : _matchByName(cleaned, _vacancyPermits, (p) => p.ownerName ?? '',
            allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _vacancyName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Vacancy $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openVacancyPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Vacancy permits matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openVacancyPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Vacancy permits. Pick a property, or tell me its address.',
        keepListening: false,
        afterSpeak: () async => _openVacancyPermitList(),
      );
    }
    return null;
  }

  /// "rodent incomplete" / "rodent new". Rodent has no permit list:
  /// New opens the inspection form directly (complaint picked there).
  /// Returns null for just "rodent" so the menu parser can open the menu.
  VoiceReply? _rodentCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Rodent inspections.',
        keepListening: false,
        afterSpeak: () async => _openRodentIncompleteList(),
      );
    }
    if (RegExp(r'\b(new|start|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Starting a new Rodent inspection. Choose the complaint number, '
        'or untick With Complaint.',
        keepListening: false,
        afterSpeak: () async => _openRodentNew(),
      );
    }
    return null;
  }

  /// Spoken name of an Ice Rink permit: the rink name (else the street).
  String _iceRinkName(IceRinkPermitModel p) => p.title;

  /// "ice rink incomplete" / "ice rink <rink or owner>" / "ice rink new".
  /// Returns null for just "ice rink" so the menu parser can open the menu.
  VoiceReply? _iceRinkCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Ice Rink inspections.',
        keepListening: false,
        afterSpeak: () async => _openIceRinkIncompleteList(),
      );
    }

    final byName = _matchByName(cleaned, _iceRinkPermits, _iceRinkName,
        allowPartial: true);
    final matches = byName.isNotEmpty
        ? byName
        : _matchByName(cleaned, _iceRinkPermits, (p) => p.nameOfOwner ?? '',
            allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _iceRinkName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Ice Rink $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openIceRinkPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Ice Rink permits matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openIceRinkPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Ice Rink permits. Pick a rink, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openIceRinkPermitList(),
      );
    }
    return null;
  }

  /// Spoken name of a Tanning permit: the establishment (else the address).
  String _tanningName(TanningPermitModel p) => p.title;

  /// "tanning incomplete" / "tanning <establishment or owner>" /
  /// "tanning new". Returns null for just "tanning" so the menu parser can
  /// open the menu.
  VoiceReply? _tanningCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Tanning inspections.',
        keepListening: false,
        afterSpeak: () async => _openTanningIncompleteList(),
      );
    }

    final byName = _matchByName(cleaned, _tanningPermits, _tanningName,
        allowPartial: true);
    final matches = byName.isNotEmpty
        ? byName
        : _matchByName(cleaned, _tanningPermits, (p) => p.ownerName ?? '',
            allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _tanningName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Tanning $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openTanningPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Tanning permits matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openTanningPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Tanning permits. Pick an establishment, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openTanningPermitList(),
      );
    }
    return null;
  }

  /// Spoken name of a Short Term Rental permit: the rental address
  /// (else the owner).
  String _strName(ShortTermRentalPermitModel p) => p.title;

  /// "short term rental incomplete" / "short term rental <address or owner>"
  /// / "short term rental new". Returns null for just "short term rental"
  /// so the menu parser can open the menu.
  VoiceReply? _strCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Short Term Rental inspections.',
        keepListening: false,
        afterSpeak: () async => _openStrIncompleteList(),
      );
    }

    final byAddress =
        _matchByName(cleaned, _strPermits, _strName, allowPartial: true);
    final matches = byAddress.isNotEmpty
        ? byAddress
        : _matchByName(cleaned, _strPermits, (p) => p.ownerName ?? '',
            allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _strName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Short Term Rental $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async => _openStrPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Short Term Rental permits matching '
        '$spoken. Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openStrPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Short Term Rental permits. Pick a property, '
        'or tell me its address.',
        keepListening: false,
        afterSpeak: () async => _openStrPermitList(),
      );
    }
    return null;
  }

  /// Spoken name of a Rooming permit: the establishment (else the address).
  String _roomingName(RoomingPermitModel p) => p.title;

  /// "rooming incomplete" / "rooming <name or address>" / "rooming new".
  /// Returns null for just "rooming" so the menu parser can open the menu.
  VoiceReply? _roomingCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Rooming House inspections.',
        keepListening: false,
        afterSpeak: () async => _openRoomingIncompleteList(),
      );
    }

    final byName = _matchByName(
        cleaned, _roomingPermits, _roomingName, allowPartial: true);
    final matches = byName.isNotEmpty
        ? byName
        : _matchByName(cleaned, _roomingPermits,
            (p) => p.businessAddress ?? '', allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _roomingName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Rooming House $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openRoomingPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Rooming House permits matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openRoomingPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Rooming House permits. Pick an establishment, '
        'or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openRoomingPermitList(),
      );
    }
    return null;
  }

  /// Spoken name of a Housing permit: the rental address (else the owner).
  String _housingName(HousingPermitModel p) => p.title;

  /// "housing incomplete" / "housing <address or owner>" / "housing new".
  /// Returns null for just "housing" so the menu parser can open the menu.
  VoiceReply? _housingCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Housing inspections.',
        keepListening: false,
        afterSpeak: () async => _openHousingIncompleteList(),
      );
    }

    final byAddress = _matchByName(
        cleaned, _housingPermits, _housingName, allowPartial: true);
    final matches = byAddress.isNotEmpty
        ? byAddress
        : _matchByName(cleaned, _housingPermits, (p) => p.ownerName ?? '',
            allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _housingName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Housing $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openHousingPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Housing permits matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openHousingPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Housing permits. Pick a property, or tell me its address.',
        keepListening: false,
        afterSpeak: () async => _openHousingPermitList(),
      );
    }
    return null;
  }

  String _bodyArtName(BodyArtPermitModel p) => p.facilityName ?? '';

  /// "body art incomplete" / "body art <facility>" / "body art new".
  /// Returns null for just "body art" so the menu parser can open the menu.
  VoiceReply? _bodyArtCommand(String cleaned) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Body Art inspections.',
        keepListening: false,
        afterSpeak: () async => _openBodyArtIncompleteList(),
      );
    }

    final matches = _matchByName(cleaned, _bodyArtPermits, _bodyArtName,
        allowPartial: true);
    if (matches.length == 1) {
      final p = matches.first;
      final name = _bodyArtName(p);
      final no = p.permitNumber ?? '';
      return VoiceReply(
        'Opening Body Art facility $name${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openBodyArtPermitList(query: name, permitId: p.id),
      );
    }
    if (matches.isNotEmpty) {
      final spoken = _spokenName(cleaned);
      return VoiceReply(
        'I found ${matches.length} Body Art facilities matching $spoken. '
        'Showing them now.',
        keepListening: false,
        afterSpeak: () async => _openBodyArtPermitList(query: spoken),
      );
    }

    if (RegExp(r'\b(new|permits?|inspection)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Body Art permits. Pick a facility, or tell me its name.',
        keepListening: false,
        afterSpeak: () async => _openBodyArtPermitList(),
      );
    }
    return null;
  }

  /// Spoken words without command / stop words ("open food pizza" → "pizza").
  String _spokenName(String cleaned) => cleaned
      .split(' ')
      .where((w) => !_businessStopWords.contains(w))
      .join(' ');

  VoiceReply? _tryBusinessCommand(
    String cleaned,
    List<MobileFoodPermitModel> permits, {
    required bool allowPartial,
  }) {
    if (permits.isEmpty) return null;

    final matches = _findBusinesses(cleaned, permits, allowPartial: allowPartial);
    if (matches.isEmpty) return null;

    if (matches.length == 1) {
      final p = matches.first;
      return VoiceReply(
        'Opening ${p.businessName}, permit ${p.permitNumber}.',
        keepListening: false,
        afterSpeak: () async =>
            _openPermitList(query: p.businessName, permitId: p.id),
      );
    }

    final spoken = _spokenName(cleaned);
    return VoiceReply(
      'I found ${matches.length} businesses matching $spoken. '
      'Showing them now.',
      keepListening: false,
      afterSpeak: () async => _openPermitList(query: spoken),
    );
  }

  /// Food version: opens the Food permit list on the spoken business.
  /// "Start New Inspection" there opens the Food inspection form
  /// (with voice answers in AI mode).
  VoiceReply? _tryFoodBusinessCommand(
    String cleaned, {
    required bool allowPartial,
  }) {
    if (_foodPermits.isEmpty) return null;

    final matches = _findFoodBusinesses(cleaned, allowPartial: allowPartial);
    if (matches.isEmpty) return null;

    if (matches.length == 1) {
      final p = matches.first;
      final name = _foodName(p);
      final no = _foodPermitNo(p);
      return VoiceReply(
        'Opening Food business $name'
        '${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openFoodPermitList(query: name, permitId: p.id),
      );
    }

    final spoken = _spokenName(cleaned);
    return VoiceReply(
      'I found ${matches.length} Food businesses matching $spoken. '
      'Showing them now.',
      keepListening: false,
      afterSpeak: () async => _openFoodPermitList(query: spoken),
    );
  }

  /// Temp Food version: opens the Temp Food permit list on the spoken
  /// business. "Start New Inspection" there opens the Temp Food form.
  VoiceReply? _tryTempFoodBusinessCommand(
    String cleaned, {
    required bool allowPartial,
  }) {
    if (_tempFoodPermits.isEmpty) return null;

    final matches =
        _findTempFoodBusinesses(cleaned, allowPartial: allowPartial);
    if (matches.isEmpty) return null;

    if (matches.length == 1) {
      final p = matches.first;
      final name = _tempFoodName(p);
      final no = _tempFoodPermitNo(p);
      return VoiceReply(
        'Opening Temporary Food business $name'
        '${no.isEmpty ? '' : ', permit $no'}. '
        'Tap Start New Inspection to begin.',
        keepListening: false,
        afterSpeak: () async =>
            _openTempFoodPermitList(query: name, permitId: p.id),
      );
    }

    final spoken = _spokenName(cleaned);
    return VoiceReply(
      'I found ${matches.length} Temporary Food businesses matching $spoken. '
      'Showing them now.',
      keepListening: false,
      afterSpeak: () async => _openTempFoodPermitList(query: spoken),
    );
  }

  /// "temp food incomplete" / "temp food <business>" / "temp food new".
  /// Returns null for just "temp food" so the menu parser can open the menu.
  VoiceReply? _tempFoodCommand(String cleaned, {required bool allowPartial}) {
    if (cleaned.contains('incomplete')) {
      return VoiceReply(
        'Opening your incomplete Temporary Food inspections.',
        keepListening: false,
        afterSpeak: () async => _openTempFoodIncompleteList(),
      );
    }
    final business =
        _tryTempFoodBusinessCommand(cleaned, allowPartial: allowPartial);
    if (business != null) return business;
    if (RegExp(r'\b(new|permits?)\b').hasMatch(cleaned)) {
      return VoiceReply(
        'Opening Temporary Food permits. Pick a business, '
        'or tell me the business name.',
        keepListening: false,
        afterSpeak: () async => _openTempFoodPermitList(),
      );
    }
    return null;
  }

  // ---------------- Programmatic expand ("auto click") ----------------

  /// Opens an inspection (and optionally a category) exactly like a user tap.
  Future<void> _autoOpen(
    InspectionMenu inspection, {
    MenuCategory? category,
  }) async {
    // Close any other open inspection (accordion behaviour)
    for (final e in _inspCtrls.entries) {
      if (e.key != inspection.id) _safeCollapse(e.value);
    }

    await _scrollTo(inspection.id);
    if (!mounted) return;

    _safeExpand(_inspCtrls[inspection.id]);

    if (category != null) {
      // Close sibling categories, then open the requested one
      for (final c in inspection.categories) {
        if (c.id != category.id) {
          _safeCollapse(_catCtrls['${inspection.id}_${c.id}']);
        }
      }
      await Future.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      _safeExpand(_catCtrls['${inspection.id}_${category.id}']);
    }
  }

  void _collapseAllTiles() {
    for (final c in _catCtrls.values) {
      _safeCollapse(c);
    }
    for (final c in _inspCtrls.values) {
      _safeCollapse(c);
    }
  }

  void _safeExpand(ExpansionTileController? c) {
    try {
      if (c != null && !c.isExpanded) c.expand();
    } catch (_) {
      // Tile not built yet – ignore
    }
  }

  void _safeCollapse(ExpansionTileController? c) {
    try {
      if (c != null && c.isExpanded) c.collapse();
    } catch (_) {
      // Tile not built yet – ignore
    }
  }

  Future<void> _scrollTo(int inspectionId) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final ctx = _tileKeys[inspectionId]?.currentContext;
    if (ctx != null && mounted) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
        alignment: 0.05,
      );
    }
  }

  // ---------------- Navigation ----------------

  bool _isMobileFood(String icon, String title) =>
      icon == 'mobile_food' || title.toLowerCase().contains('mobile food');

  bool _isMobileFoodNew(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isMobile = _isMobileFood(inspection.icon, inspection.title) ||
        (category != null && _isMobileFood(category.icon, category.title));
    final isNew = sub.icon == 'new' ||
        RegExp(r'\bnew\b').hasMatch(sub.title.toLowerCase());
    return isMobile && isNew;
  }

  bool _isMobileFoodIncomplete(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isMobile = _isMobileFood(inspection.icon, inspection.title) ||
        (category != null && _isMobileFood(category.icon, category.title));
    final isIncomplete = sub.icon == 'incomplete' ||
        sub.title.toLowerCase().contains('incomplete');
    return isMobile && isIncomplete;
  }

  bool _isSchedule(MenuSubCategory sub) =>
      sub.icon == 'schedule' || sub.title.toLowerCase().contains('schedule');

  /// The plain "Food" menu (not Mobile Food / Temporary Food).
  bool _isFoodMenu(String icon, String title) {
    if (icon == 'food') return true;
    final t = title.toLowerCase();
    return t.contains('food') && !t.contains('mobile') && !t.contains('temp');
  }

  /// True when the tapped / spoken item is inside the plain Food section.
  /// Category wins: Food inspection → Mobile Food category is not "Food".
  bool _isFoodSection(InspectionMenu inspection, MenuCategory? category) =>
      category != null
          ? _isFoodMenu(category.icon, category.title)
          : _isFoodMenu(inspection.icon, inspection.title);

  /// The "Temporary Food" menu.
  bool _isTempFoodMenu(String icon, String title) {
    if (icon == 'temp_food') return true;
    final t = title.toLowerCase();
    return t.contains('temp') && t.contains('food');
  }

  /// True when the tapped / spoken item is inside the Temporary Food section.
  bool _isTempFoodSection(InspectionMenu inspection, MenuCategory? category) =>
      category != null
          ? _isTempFoodMenu(category.icon, category.title)
          : _isTempFoodMenu(inspection.icon, inspection.title);

  /// Temp Food → Incomplete opens the saved Temp Food inspections.
  bool _isTempFoodIncomplete(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isIncomplete = sub.icon == 'incomplete' ||
        sub.title.toLowerCase().contains('incomplete');
    return _isTempFoodSection(inspection, category) && isIncomplete;
  }

  /// Temp Food → New (or a "Permits" item) opens the temp food permit list.
  bool _isTempFoodPermits(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final t = sub.title.toLowerCase();
    final isNewOrPermit = sub.icon == 'new' ||
        RegExp(r'\bnew\b').hasMatch(t) ||
        t.contains('permit');
    return _isTempFoodSection(inspection, category) && isNewOrPermit;
  }

  /// The "Tobacco" menu.
  bool _isTobaccoMenu(String icon, String title) =>
      icon == 'tobacco' || title.toLowerCase().contains('tobacco');

  /// True when the tapped / spoken item is inside the Tobacco section.
  bool _isTobaccoSection(InspectionMenu inspection, MenuCategory? category) =>
      category != null
          ? _isTobaccoMenu(category.icon, category.title)
          : _isTobaccoMenu(inspection.icon, inspection.title);

  /// Tobacco → Incomplete opens the saved Tobacco inspections.
  bool _isTobaccoIncomplete(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isIncomplete = sub.icon == 'incomplete' ||
        sub.title.toLowerCase().contains('incomplete');
    return _isTobaccoSection(inspection, category) && isIncomplete;
  }

  /// Tobacco → New (or a "Permits" item) opens the tobacco permit list.
  bool _isTobaccoPermits(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final t = sub.title.toLowerCase();
    final isNewOrPermit = sub.icon == 'new' ||
        RegExp(r'\bnew\b').hasMatch(t) ||
        t.contains('permit');
    return _isTobaccoSection(inspection, category) && isNewOrPermit;
  }

  /// The "Pool" menu.
  bool _isPoolMenu(String icon, String title) {
    if (icon == 'pool') return true;
    final t = title.toLowerCase();
    return t.contains('pool') || t.contains('swimming');
  }

  /// True when the tapped / spoken item is inside the Pool section.
  bool _isPoolSection(InspectionMenu inspection, MenuCategory? category) =>
      category != null
          ? _isPoolMenu(category.icon, category.title)
          : _isPoolMenu(inspection.icon, inspection.title);

  /// Pool → Incomplete opens the saved Pool inspections.
  bool _isPoolIncomplete(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isIncomplete = sub.icon == 'incomplete' ||
        sub.title.toLowerCase().contains('incomplete');
    return _isPoolSection(inspection, category) && isIncomplete;
  }

  /// Pool → New (or a "Permits" item) opens the pool permit list.
  bool _isPoolPermits(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final t = sub.title.toLowerCase();
    final isNewOrPermit = sub.icon == 'new' ||
        RegExp(r'\bnew\b').hasMatch(t) ||
        t.contains('permit');
    return _isPoolSection(inspection, category) && isNewOrPermit;
  }

  /// The "Camp" menu (Nursing → Camp, "Recreational Camp" …).
  bool _isCampMenu(String icon, String title) =>
      icon == 'camp' || RegExp(r'\bcamps?\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Camp: the item itself
  /// ("Camp"), its category, or (no category) its inspection.
  bool _isCampTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isCampMenu(sub.icon, sub.title) ||
      (category != null
          ? _isCampMenu(category.icon, category.title)
          : _isCampMenu(inspection.icon, inspection.title));

  /// Camp → Incomplete / Schedule / New (anything else = permit list).
  void _openCampFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openCampIncompleteList();
    } else if (_isSchedule(sub)) {
      _openCampScheduleList();
    } else {
      _openCampPermitList();
    }
  }

  /// What the AI Guide says before [_openCampFor].
  String _campSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Camp inspections.';
    }
    if (_isSchedule(sub)) return 'Opening your Camp inspection schedules.';
    return 'Opening Camp permits. Pick a camp, or tell me its name.';
  }

  /// The "Body Art" menu (Nursing → Body Art).
  bool _isBodyArtMenu(String icon, String title) =>
      icon == 'body_art' ||
      RegExp(r'\b(body\s*art|tattoo\w*|piercing)\b')
          .hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Body Art: the item itself
  /// ("Body Art"), its category, or (no category) its inspection.
  bool _isBodyArtTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isBodyArtMenu(sub.icon, sub.title) ||
      (category != null
          ? _isBodyArtMenu(category.icon, category.title)
          : _isBodyArtMenu(inspection.icon, inspection.title));

  /// Body Art → Incomplete / New (anything else = permit list).
  /// Body Art has no schedules.
  void _openBodyArtFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openBodyArtIncompleteList();
    } else if (_isSchedule(sub)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Body Art has no inspection schedules.')),
      );
    } else {
      _openBodyArtPermitList();
    }
  }

  /// What the AI Guide says before [_openBodyArtFor].
  String _bodyArtSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Body Art inspections.';
    }
    if (_isSchedule(sub)) return 'Body Art has no inspection schedules.';
    return 'Opening Body Art permits. Pick a facility, or tell me its name.';
  }

  /// The "Vacancy" menu.
  bool _isVacancyMenu(String icon, String title) =>
      icon == 'vacancy' ||
      RegExp(r'\bvacanc(?:y|ies)\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Vacancy: the item itself,
  /// its category, or (no category) its inspection.
  bool _isVacancyTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isVacancyMenu(sub.icon, sub.title) ||
      (category != null
          ? _isVacancyMenu(category.icon, category.title)
          : _isVacancyMenu(inspection.icon, inspection.title));

  /// Vacancy → Incomplete / Schedule / New (anything else = permit list).
  void _openVacancyFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openVacancyIncompleteList();
    } else if (_isSchedule(sub)) {
      _openVacancyScheduleList();
    } else {
      _openVacancyPermitList();
    }
  }

  /// What the AI Guide says before [_openVacancyFor].
  String _vacancySayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Vacancy inspections.';
    }
    if (_isSchedule(sub)) return 'Opening your Vacancy inspection schedules.';
    return 'Opening Vacancy permits. Pick a property, or tell me its address.';
  }

  /// The "Housing" menu ("Housing", "Housing" …).
  bool _isHousingMenu(String icon, String title) =>
      icon == 'housing' ||
      RegExp(r'\bhousing\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Housing: the item itself,
  /// its category, or (no category) its inspection.
  bool _isHousingTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isHousingMenu(sub.icon, sub.title) ||
      (category != null
          ? _isHousingMenu(category.icon, category.title)
          : _isHousingMenu(inspection.icon, inspection.title));

  /// Housing → Incomplete / Schedule / New (anything else = permit list).
  void _openHousingFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openHousingIncompleteList();
    } else if (_isSchedule(sub)) {
      _openHousingScheduleList();
    } else {
      _openHousingPermitList();
    }
  }

  /// What the AI Guide says before [_openHousingFor].
  String _housingSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Housing inspections.';
    }
    if (_isSchedule(sub)) return 'Opening your Housing inspection schedules.';
    return 'Opening Housing permits. Pick a property, or tell me its address.';
  }

  /// The "Ice Rink" menu ("Ice Rink", "Skating Rink" …).
  bool _isIceRinkMenu(String icon, String title) =>
      icon == 'ice_rink' ||
      RegExp(r'\b(ice[ -]?rinks?|skating rinks?)\b')
          .hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Ice Rink: the item
  /// itself, its category, or (no category) its inspection.
  bool _isIceRinkTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isIceRinkMenu(sub.icon, sub.title) ||
      (category != null
          ? _isIceRinkMenu(category.icon, category.title)
          : _isIceRinkMenu(inspection.icon, inspection.title));

  /// Ice Rink → Incomplete / New. Ice Rink has no schedules, so a
  /// "Schedule" item opens the permit list.
  void _openIceRinkFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openIceRinkIncompleteList();
    } else {
      _openIceRinkPermitList();
    }
  }

  /// What the AI Guide says before [_openIceRinkFor].
  String _iceRinkSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Ice Rink inspections.';
    }
    if (_isSchedule(sub)) {
      return 'Ice Rink has no schedules. Opening Ice Rink permits.';
    }
    return 'Opening Ice Rink permits. Pick a rink, or tell me its name.';
  }

  /// The "Tanning" menu ("Tanning", "Tanning Facility" …).
  bool _isTanningMenu(String icon, String title) =>
      icon == 'tanning' || RegExp(r'\btanning\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Tanning: the item
  /// itself, its category, or (no category) its inspection.
  bool _isTanningTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isTanningMenu(sub.icon, sub.title) ||
      (category != null
          ? _isTanningMenu(category.icon, category.title)
          : _isTanningMenu(inspection.icon, inspection.title));

  /// Tanning → Incomplete / Schedule / New (else = permit list).
  void _openTanningFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openTanningIncompleteList();
    } else if (_isSchedule(sub)) {
      _openTanningScheduleList();
    } else {
      _openTanningPermitList();
    }
  }

  /// What the AI Guide says before [_openTanningFor].
  String _tanningSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Tanning inspections.';
    }
    if (_isSchedule(sub)) {
      return 'Opening your Tanning inspection schedules.';
    }
    return 'Opening Tanning permits. Pick an establishment, '
        'or tell me its name.';
  }

  /// The "Short Term Rental" menu.
  bool _isStrMenu(String icon, String title) =>
      icon == 'short_term_rental' ||
      RegExp(r'\bshort[ -]?term\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Short Term Rental: the
  /// item itself, its category, or (no category) its inspection.
  bool _isStrTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isStrMenu(sub.icon, sub.title) ||
      (category != null
          ? _isStrMenu(category.icon, category.title)
          : _isStrMenu(inspection.icon, inspection.title));

  /// Short Term Rental → Incomplete / Schedule / New (else = permit list).
  void _openStrFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openStrIncompleteList();
    } else if (_isSchedule(sub)) {
      _openStrScheduleList();
    } else {
      _openStrPermitList();
    }
  }

  /// What the AI Guide says before [_openStrFor].
  String _strSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Short Term Rental inspections.';
    }
    if (_isSchedule(sub)) {
      return 'Opening your Short Term Rental inspection schedules.';
    }
    return 'Opening Short Term Rental permits. Pick a property, '
        'or tell me its address.';
  }

  /// The "Rooming" menu ("Rooming", "Rooming House" …).
  bool _isRoomingMenu(String icon, String title) =>
      icon == 'rooming' ||
      RegExp(r'\brooming\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Rooming: the item itself,
  /// its category, or (no category) its inspection.
  bool _isRoomingTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isRoomingMenu(sub.icon, sub.title) ||
      (category != null
          ? _isRoomingMenu(category.icon, category.title)
          : _isRoomingMenu(inspection.icon, inspection.title));

  /// Rooming → Incomplete / Schedule / New (anything else = permit list).
  void _openRoomingFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openRoomingIncompleteList();
    } else if (_isSchedule(sub)) {
      _openRoomingScheduleList();
    } else {
      _openRoomingPermitList();
    }
  }

  /// What the AI Guide says before [_openRoomingFor].
  String _roomingSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Rooming House inspections.';
    }
    if (_isSchedule(sub)) {
      return 'Opening your Rooming House inspection schedules.';
    }
    return 'Opening Rooming House permits. Pick an establishment, '
        'or tell me its name.';
  }

  /// The "Rodent" menu ("Rodent", "Rodent Control" …).
  bool _isRodentMenu(String icon, String title) =>
      icon == 'rodent' ||
      RegExp(r'\b(rodents?|rats?|pest)\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Rodent: the item itself,
  /// its category, or (no category) its inspection.
  bool _isRodentTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isRodentMenu(sub.icon, sub.title) ||
      (category != null
          ? _isRodentMenu(category.icon, category.title)
          : _isRodentMenu(inspection.icon, inspection.title));

  /// Rodent → Incomplete / Schedule / New (anything else = new inspection).
  void _openRodentFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openRodentIncompleteList();
    } else if (_isSchedule(sub)) {
      _openRodentScheduleList();
    } else {
      _openRodentNew();
    }
  }

  /// What the AI Guide says before [_openRodentFor].
  String _rodentSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Rodent inspections.';
    }
    if (_isSchedule(sub)) return 'Opening your Rodent inspection schedules.';
    return 'Starting a new Rodent inspection.';
  }

  /// The "Hotel" menu ("Hotel", "Hotel / Motel", "Lodging" …).
  bool _isHotelMenu(String icon, String title) =>
      icon == 'hotel' ||
      RegExp(r'\b(hotels?|motels?|lodging)\b').hasMatch(title.toLowerCase());

  /// True when the tapped / spoken item belongs to Hotel: the item itself,
  /// its category, or (no category) its inspection.
  bool _isHotelTarget(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) =>
      _isHotelMenu(sub.icon, sub.title) ||
      (category != null
          ? _isHotelMenu(category.icon, category.title)
          : _isHotelMenu(inspection.icon, inspection.title));

  /// Hotel → Incomplete / Schedule / New (anything else = permit list).
  void _openHotelFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      _openHotelIncompleteList();
    } else if (_isSchedule(sub)) {
      _openHotelScheduleList();
    } else {
      _openHotelPermitList();
    }
  }

  /// What the AI Guide says before [_openHotelFor].
  String _hotelSayFor(MenuSubCategory sub) {
    final t = sub.title.toLowerCase();
    if (sub.icon == 'incomplete' || t.contains('incomplete')) {
      return 'Opening your incomplete Hotel inspections.';
    }
    if (_isSchedule(sub)) return 'Opening your Hotel inspection schedules.';
    return 'Opening Hotel permits. Pick an establishment, or tell me its name.';
  }

  /// Which schedule list a "Schedule" menu item belongs to.
  _ScheduleKind _scheduleKindFor(
    InspectionMenu inspection,
    MenuCategory? category,
  ) {
    if (category != null
        ? _isTanningMenu(category.icon, category.title)
        : _isTanningMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.tanning;
    }
    if (category != null
        ? _isStrMenu(category.icon, category.title)
        : _isStrMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.shortTermRental;
    }
    if (category != null
        ? _isRoomingMenu(category.icon, category.title)
        : _isRoomingMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.rooming;
    }
    if (category != null
        ? _isRodentMenu(category.icon, category.title)
        : _isRodentMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.rodent;
    }
    if (category != null
        ? _isHousingMenu(category.icon, category.title)
        : _isHousingMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.housing;
    }
    if (category != null
        ? _isVacancyMenu(category.icon, category.title)
        : _isVacancyMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.vacancy;
    }
    if (category != null
        ? _isHotelMenu(category.icon, category.title)
        : _isHotelMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.hotel;
    }
    if (category != null
        ? _isCampMenu(category.icon, category.title)
        : _isCampMenu(inspection.icon, inspection.title)) {
      return _ScheduleKind.camp;
    }
    if (_isPoolSection(inspection, category)) return _ScheduleKind.pool;
    if (_isTobaccoSection(inspection, category)) return _ScheduleKind.tobacco;
    if (_isTempFoodSection(inspection, category)) return _ScheduleKind.tempFood;
    if (_isFoodSection(inspection, category)) return _ScheduleKind.food;
    return _ScheduleKind.mobileFood;
  }

  void _openSchedulesOf(_ScheduleKind kind) {
    switch (kind) {
      case _ScheduleKind.food:
        _openFoodScheduleList();
      case _ScheduleKind.tempFood:
        _openTempFoodScheduleList();
      case _ScheduleKind.mobileFood:
        _openScheduleList();
      case _ScheduleKind.tobacco:
        _openTobaccoScheduleList();
      case _ScheduleKind.pool:
        _openPoolScheduleList();
      case _ScheduleKind.camp:
        _openCampScheduleList();
      case _ScheduleKind.hotel:
        _openHotelScheduleList();
      case _ScheduleKind.vacancy:
        _openVacancyScheduleList();
      case _ScheduleKind.housing:
        _openHousingScheduleList();
      case _ScheduleKind.rooming:
        _openRoomingScheduleList();
      case _ScheduleKind.shortTermRental:
        _openStrScheduleList();
      case _ScheduleKind.tanning:
        _openTanningScheduleList();
      case _ScheduleKind.rodent:
        _openRodentScheduleList();
    }
  }

  /// Food → Incomplete opens the saved (not submitted) Food inspections.
  bool _isFoodIncomplete(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final isIncomplete = sub.icon == 'incomplete' ||
        sub.title.toLowerCase().contains('incomplete');
    return _isFoodSection(inspection, category) && isIncomplete;
  }

  /// Food → New (or a "Permits" item) opens the food permit list.
  bool _isFoodPermits(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    final t = sub.title.toLowerCase();
    final isNewOrPermit = sub.icon == 'new' ||
        RegExp(r'\bnew\b').hasMatch(t) ||
        t.contains('permit');
    return _isFoodSection(inspection, category) && isNewOrPermit;
  }

  /// Only one microphone may listen at a time: the inspection screen has
  /// its own AI Guide, so the Dashboard panel is closed before leaving.
  Future<void> _stopDashboardVoice() async {
    if (!_isAi) return;
    try {
      await _voiceVM.closePanel();
    } catch (e) {
      debugPrint('⚠️ Close voice panel error: $e');
    }
  }

  Future<void> _openIncompleteList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const MobileFoodIncompleteListScreen()),
    );
  }

  /// Saved Food inspections (FoodInspection table, logged-in user).
  Future<void> _openFoodIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodIncompleteListScreen(
          initialQuery: query,
          enableVoice: _isAi, // voice answers only in AI mode
        ),
      ),
    );
  }

  /// Food permits (already synced, shared ViewModel).
  Future<void> _openFoodPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final foodPermitVM = _foodPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodPermitListScreen(
          viewModel: foodPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          // "Start New Inspection" in the permit popup → Food inspection form
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FoodDetailsScreen(
                mode: FoodInspectionEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                enableVoice: _isAi, // voice answers only in AI mode
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Saved Temporary Food inspections (TempFoodInspection table).
  Future<void> _openTempFoodIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TempFoodIncompleteListScreen(
          initialQuery: query,
          enableVoice: _isAi, // voice answers only in AI mode
        ),
      ),
    );
  }

  /// Temporary Food permits (already synced, shared ViewModel).
  Future<void> _openTempFoodPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tempFoodPermitVM = _tempFoodPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TempFoodPermitListScreen(
          viewModel: tempFoodPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          // "Start New Inspection" → Temporary Food inspection form
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TempFoodDetailsScreen(
                mode: TempFoodInspectionEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
                enableVoice: _isAi, // voice answers only in AI mode
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Temporary Food schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Temp Food permit list on that business.
  Future<void> _openTempFoodScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tempFoodScheduleVM = _tempFoodScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TempFoodInspectionScheduleScreen(
          viewModel: tempFoodScheduleVM,
          onScheduleTap: (s) {
            final id = s.tempFoodPermitId;
            final permit = id == null
                ? null
                : _tempFoodPermits.where((p) => p.id == id).firstOrNull;
                
            _openTempFoodPermitList(
              query: s.businessName ??
                  (permit == null ? null : _tempFoodName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
            
          },
        ),
      ),
    );
  }

  // ---------------- Vacancy ----------------

  /// Saved Vacancy inspections (VacancyInspection table, logged-in user).
  Future<void> _openVacancyIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VacancyIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Vacancy permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Vacancy inspection form
  /// (Establishment → Inspection Form → Final Submit → Email).
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openVacancyPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final vacancyPermitVM = _vacancyPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VacancyPermitListScreen(
          viewModel: vacancyPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VacancyDetailsScreen(
                mode: VacancyEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit → "schedule_id"
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Vacancy schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Vacancy permit list on that property.
  Future<void> _openVacancyScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final vacancyScheduleVM = _vacancyScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => VacancyInspectionScheduleScreen(
          viewModel: vacancyScheduleVM,
          onScheduleTap: (s) {
            final id = s.permitId;
            final permit = id == null ? null : _vacancyPermitVM.byId(id);
            _openVacancyPermitList(
              query: s.rentalAddress ??
                  (permit == null ? null : _vacancyName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  // ---------------- Housing ----------------

  /// Saved Housing inspections (HousingInspection table, logged-in user).
  Future<void> _openHousingIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HousingIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Housing permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Housing inspection form
  /// (Establishment → Inspection Form → Final Submit → Email).
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openHousingPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final housingPermitVM = _housingPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HousingPermitListScreen(
          viewModel: housingPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => HousingDetailsScreen(
                mode: HousingEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit → "schedule_id"
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Housing schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Housing permit list on that property.
  Future<void> _openHousingScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final housingScheduleVM = _housingScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HousingInspectionScheduleScreen(
          viewModel: housingScheduleVM,
          onScheduleTap: (s) {
            final id = s.permitId;
            final permit = id == null ? null : _housingPermitVM.byId(id);
            _openHousingPermitList(
              query: s.rentalAddress ??
                  (permit == null ? null : _housingName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  // ---------------- Rooming ----------------

  /// Saved Rooming inspections (RoomingInspection table, logged-in user).
  Future<void> _openRoomingIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomingIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Rooming permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Rooming inspection form
  /// (Establishment → Inspection Form → Final Submit → Email).
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openRoomingPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final roomingPermitVM = _roomingPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomingPermitListScreen(
          viewModel: roomingPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RoomingDetailsScreen(
                mode: RoomingEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit → "schedule_id"
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Rooming schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Rooming permit list on that establishment.
  Future<void> _openRoomingScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final roomingScheduleVM = _roomingScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RoomingInspectionScheduleScreen(
          viewModel: roomingScheduleVM,
          onScheduleTap: (s) {
            final id = s.permitId;
            final permit = id == null ? null : _roomingPermitVM.byId(id);
            _openRoomingPermitList(
              query: s.establishmentName ??
                  (permit == null ? null : _roomingName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  // ---------------- Ice Rink ----------------

  /// Saved Ice Rink inspections (IceRinkInspection table).
  Future<void> _openIceRinkIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IceRinkIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Ice Rink permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the inspection form
  /// (Establishment → Air Test → Inspection → Final Submit → Email).
  Future<void> _openIceRinkPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final iceRinkPermitVM = _iceRinkPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => IceRinkPermitListScreen(
          viewModel: iceRinkPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => IceRinkDetailsScreen(
                mode: IceRinkEntryMode.newInspection,
                permit: p,
                permitId: p.id,
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------- Tanning ----------------

  /// Saved Tanning inspections (TanningInspection table).
  Future<void> _openTanningIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TanningIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Tanning permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the inspection form
  /// (Establishment → Inspection Form → Final Submit → Email).
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openTanningPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tanningPermitVM = _tanningPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TanningPermitListScreen(
          viewModel: tanningPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => TanningDetailsScreen(
                mode: TanningEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit → "schedule_id"
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Tanning schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the permit list on that establishment.
  Future<void> _openTanningScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tanningScheduleVM = _tanningScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TanningInspectionScheduleScreen(
          viewModel: tanningScheduleVM,
          onScheduleTap: (s) {
            final id = s.permitId;
            final permit = id == null ? null : _tanningPermitVM.byId(id);
            _openTanningPermitList(
              query: s.establishmentName ??
                  (permit == null ? null : _tanningName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  // ---------------- Short Term Rental ----------------

  /// Saved Short Term Rental inspections (ShortTermRentalInspection table).
  Future<void> _openStrIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ShortTermRentalIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Short Term Rental permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the inspection form
  /// (Establishment → Inspection Form → Final Submit → Email).
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openStrPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final strPermitVM = _strPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShortTermRentalPermitListScreen(
          viewModel: strPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          onPermitTap: (p) => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ShortTermRentalDetailsScreen(
                mode: ShortTermRentalEntryMode.newInspection,
                permit: p,
                permitId: p.id,
                // only for the schedule's own permit → "schedule_id"
                scheduleId: (scheduleId != null && p.id == permitId)
                    ? scheduleId
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Short Term Rental schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the permit list on that property.
  Future<void> _openStrScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final strScheduleVM = _strScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShortTermRentalInspectionScheduleScreen(
          viewModel: strScheduleVM,
          onScheduleTap: (s) {
            final id = s.permitId;
            final permit = id == null ? null : _strPermitVM.byId(id);
            _openStrPermitList(
              query: s.rentalAddress ??
                  (permit == null ? null : _strName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  // ---------------- Rodent ----------------

  /// Rodent → New: no permit list, the inspection form opens directly
  /// (Establishment tab: With Complaint + Complainant Number).
  Future<void> _openRodentNew() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RodentDetailsScreen()),
    );
    if (mounted) await _rodentDataVM.loadLocal();
  }

  /// Saved Rodent inspections (RodentInspection table, logged-in user).
  Future<void> _openRodentIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RodentIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Rodent schedules (rodent/schedule-list). Tapping one opens the
  /// details screen filled from its complaint, with its schedule_id.
  Future<void> _openRodentScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const RodentInspectionScheduleScreen(),
      ),
    );
    // The list can download again (pull to refresh) → refresh the counts.
    if (mounted) await _rodentDataVM.loadLocal();
  }

  // ---------------- Hotel ----------------

  /// Saved Hotel inspections (HotelInspection table, logged-in user).
  Future<void> _openHotelIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HotelIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Hotel permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Hotel inspection form
  /// (Establishment → Inspection Items → Final Submit → Email).
  Future<void> _openHotelPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final hotelPermitVM = _hotelPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HotelPermitListScreen(
          viewModel: hotelPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
        ),
      ),
    );
  }

  /// Hotel schedules (already synced, shared ViewModel).
  /// Tapping a schedule starts the inspection with its schedule_id.
  Future<void> _openHotelScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final hotelScheduleVM = _hotelScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HotelScheduleListScreen(viewModel: hotelScheduleVM),
      ),
    );
  }

  // ---------------- Nursing → Body Art ----------------

  /// Saved Body Art inspections (BodyArtInspection table, logged-in user).
  Future<void> _openBodyArtIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BodyArtIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Body Art permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Body Art inspection form
  /// (Establishment → Inspection Items → Final Submit → Email).
  Future<void> _openBodyArtPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final bodyArtPermitVM = _bodyArtPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BodyArtPermitListScreen(
          viewModel: bodyArtPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
        ),
      ),
    );
  }

  // ---------------- Nursing → Camp ----------------

  /// Saved Camp inspections (CampInspection table, logged-in user).
  Future<void> _openCampIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CampIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Camp permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Camp inspection form.
  /// [scheduleId] only applies to [permitId] (opened from a schedule).
  Future<void> _openCampPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final campPermitVM = _campPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CampPermitListScreen(
          viewModel: campPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          scheduleId: scheduleId,
        ),
      ),
    );
  }

  /// Camp schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Camp permit list on that camp.
  Future<void> _openCampScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final campScheduleVM = _campScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CampInspectionScheduleScreen(
          viewModel: campScheduleVM,
          onScheduleTap: (s) {
            final id = s.campPermitId;
            final permit = id == null ? null : _campPermitVM.byId(id);
            _openCampPermitList(
              query: s.campName ?? permit?.campName,
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
            );
          },
        ),
      ),
    );
  }

  /// Saved Pool inspections (PoolInspection table, logged-in user).
  Future<void> _openPoolIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PoolIncompleteListScreen(initialQuery: query),
      ),
    );
  }

  /// Pool permits (already synced, shared ViewModel).
  /// "Start New Inspection" there opens the Pool inspection form.
  Future<void> _openPoolPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final poolPermitVM = _poolPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PoolPermitListScreen(
          viewModel: poolPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
        ),
      ),
    );
  }

  /// Pool schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Pool permit list on that pool.
  Future<void> _openPoolScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final poolScheduleVM = _poolScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PoolInspectionScheduleScreen(
          viewModel: poolScheduleVM,
          onScheduleTap: (s) {
            final id = s.poolPermitId;
            final permit = id == null
                ? null
                : _poolPermits.where((p) => p.id == id).firstOrNull;
            _openPoolPermitList(
              query: s.businessName ??
                  (permit == null ? null : _poolName(permit)),
              permitId: id,
            );
          },
        ),
      ),
    );
  }

  /// Saved Tobacco inspections (TobaccoInspection table, logged-in user).
  Future<void> _openTobaccoIncompleteList({String? query}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TobaccoIncompleteListScreen(
          initialQuery: query,
          enableVoice: _isAi, // voice answers only in AI mode
        ),
      ),
    );
  }

  /// Tobacco permits (already synced, shared ViewModel).
  /// [scheduleId] / [inspectorId] only apply to the schedule's own permit.
  Future<void> _openTobaccoPermitList({
    String? query,
    int? permitId,
    int? scheduleId,
    int? inspectorId,
  }) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tobaccoPermitVM = _tobaccoPermitVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TobaccoPermitListScreen(
          viewModel: tobaccoPermitVM,
          initialQuery: query,
          highlightPermitId: permitId,
          // "Start New Inspection" → Tobacco inspection form
          onPermitTap: (p) {
            final fromSchedule = scheduleId != null && p.id == permitId;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TobaccoDetailsScreen(
                  mode: TobaccoInspectionEntryMode.newInspection,
                  permit: p,
                  permitId: p.id,
                  // → "schedule_id" (0 = normal inspection)
                  scheduleId: fromSchedule ? scheduleId : 0,
                  inspectorId: fromSchedule ? inspectorId : null,
                  enableVoice: _isAi, // voice answers only in AI mode
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Tobacco schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Tobacco permit list on that business.
  Future<void> _openTobaccoScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final tobaccoScheduleVM = _tobaccoScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TobaccoInspectionScheduleScreen(
          viewModel: tobaccoScheduleVM,
          enableVoice: _isAi,
          onScheduleTap: (s) {
            final id = s.tobaccoPermitId;
            final permit = id == null
                ? null
                : _tobaccoPermits.where((p) => p.id == id).firstOrNull;
            _openTobaccoPermitList(
              query: s.businessName ??
                  (permit == null ? null : _tobaccoName(permit)),
              permitId: id,
              scheduleId: s.id, // → "schedule_id"
              inspectorId: s.inspectorId,
            );
          },
        ),
      ),
    );
  }

  /// Mobile Food inspection schedules (already synced, shared ViewModel).
  Future<void> _openScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final scheduleVM = _scheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MobileFoodInspectionScheduleView(
          viewModel: scheduleVM,
          onScheduleTap: (s) {
            final id = s.mobileFoodPermitId;
            final permit = id == null
                ? null
                : context
                    .read<MobileFoodPermitViewModel>()
                    .permits
                    .where((p) => p.id == id)
                    .firstOrNull;
            // Open the permit list on that business to start the inspection.
            _openPermitList(query: permit?.businessName, permitId: id);
          },
        ),
      ),
    );
  }

  /// Food inspection schedules (already synced, shared ViewModel).
  /// Tapping a schedule opens the Food permit list on that business,
  /// where "Start New Inspection" opens the Food inspection form.
  Future<void> _openFoodScheduleList() async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    final foodScheduleVM = _foodScheduleVM;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodInspectionScheduleScreen(
          viewModel: foodScheduleVM,
          onScheduleTap: (s) {
            final id = s.foodPermitId;
            final permit = id == null
                ? null
                : _foodPermits.where((p) => p.id == id).firstOrNull;
            _openFoodPermitList(
              query: s.businessName ?? (permit == null ? null : _foodName(permit)),
              permitId: id,
            );
          },
        ),
      ),
    );
  }

  /// App bar button: choose which schedules to open.
  Future<void> _pickSchedules() async {
    final kind = await showModalBottomSheet<_ScheduleKind>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true, // 9 rows: may need more than half the screen
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
         child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(_icon('food')),
              title: const Text('Food Schedules'),
              trailing: Text('${_foodScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.food),
            ),
            ListTile(
              leading: Icon(_icon('temp_food')),
              title: const Text('Temporary Food Schedules'),
              trailing: Text('${_tempFoodScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.tempFood),
            ),
            ListTile(
              leading: Icon(_icon('mobile_food')),
              title: const Text('Mobile Food Schedules'),
              trailing: Text('${_scheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.mobileFood),
            ),
            ListTile(
              leading: Icon(_icon('tobacco')),
              title: const Text('Tobacco Schedules'),
              trailing: Text('${_tobaccoScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.tobacco),
            ),
            ListTile(
              leading: Icon(_icon('pool')),
              title: const Text('Pool Schedules'),
              trailing: Text('${_poolScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.pool),
            ),
            ListTile(
              leading: Icon(_icon('camp')),
              title: const Text('Camp Schedules'),
              trailing: Text('${_campScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.camp),
            ),
            ListTile(
              leading: Icon(_icon('hotel')),
              title: const Text('Hotel Schedules'),
              trailing: Text('${_hotelScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.hotel),
            ),
            ListTile(
              leading: Icon(_icon('vacancy')),
              title: const Text('Vacancy Schedules'),
              trailing: Text('${_vacancyScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.vacancy),
            ),
            ListTile(
              leading: Icon(_icon('housing')),
              title: const Text('Housing Schedules'),
              trailing: Text('${_housingScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.housing),
            ),
            ListTile(
              leading: Icon(_icon('rooming')),
              title: const Text('Rooming House Schedules'),
              trailing: Text('${_roomingScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.rooming),
            ),
            ListTile(
              leading: Icon(_icon('short_term_rental')),
              title: const Text('Short Term Rental Schedules'),
              trailing: Text('${_strScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.shortTermRental),
            ),
            ListTile(
              leading: Icon(_icon('tanning')),
              title: const Text('Tanning Schedules'),
              trailing: Text('${_tanningScheduleVM.totalCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.tanning),
            ),
            ListTile(
              leading: Icon(_icon('rodent')),
              title: const Text('Rodent Schedules'),
              trailing: Text('${_rodentDataVM.scheduleCount}'),
              onTap: () => Navigator.pop(ctx, _ScheduleKind.rodent),
            ),
            const SizedBox(height: 8),
          ],
         ),
        ),
      ),
    );
    if (!mounted || kind == null) return;
    _openSchedulesOf(kind);
  }

  /// Opens a saved inspection at a tab (4 = Email / PDF).
  Future<void> _openInspection(String inspectionId, int step) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodMobileDetailsScreen(
          mode: InspectionEntryMode.incomplete,
          inspectionId: inspectionId,
          initialStep: step,
          enableVoice: _isAi, // voice answers only in AI mode
        ),
      ),
    );
  }

  /// AI Guide "submit": opens the inspection on the Final Submit tab and
  /// submits it (inspection → items → temperatures). On success the
  /// screen deletes it from Incomplete and comes back here with a
  /// "submitted successfully" message. If a required field is missing
  /// (e.g. a signature), the Final Submit tab stays open to complete it.
  Future<void> _autoSubmitInspection(String inspectionId) async {
    if (!mounted) return;
    await _stopDashboardVoice(); // stop listening while it submits
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FoodMobileDetailsScreen(
          mode: InspectionEntryMode.incomplete,
          inspectionId: inspectionId,
          autoSubmit: true,
          enableVoice: _isAi,
        ),
      ),
    );
  }

  Future<void> _openPermitList({String? query, int? permitId}) async {
    if (!mounted) return;
    await _stopDashboardVoice();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MobileFoodPermitListScreen(
          initialQuery: query,
          highlightPermitId: permitId,
        ),
      ),
    );
  }

  void _onSubCategoryTap(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    debugPrint('➡️ inspection: ${inspection.id}, '
        'category: ${category?.id}, sub: ${sub.id}, mode: ${widget.mode.name}');

    // Ice Rink → New / Incomplete (no schedules)
    if (_isIceRinkTarget(inspection, category, sub)) {
      _openIceRinkFor(sub);
      return;
    }

    // Tanning → New / Incomplete / Schedule
    if (_isTanningTarget(inspection, category, sub)) {
      _openTanningFor(sub);
      return;
    }

    // Short Term Rental → New / Incomplete / Schedule
    if (_isStrTarget(inspection, category, sub)) {
      _openStrFor(sub);
      return;
    }

    // Rooming → New / Incomplete / Schedule
    // (before Housing / Vacancy: "Rooming House" ≠ "Housing")
    if (_isRoomingTarget(inspection, category, sub)) {
      _openRoomingFor(sub);
      return;
    }

    // Rodent → New / Incomplete / Schedule
    if (_isRodentTarget(inspection, category, sub)) {
      _openRodentFor(sub);
      return;
    }

    // Vacancy → New / Incomplete / Schedule
    if (_isVacancyTarget(inspection, category, sub)) {
      _openVacancyFor(sub);
      return;
    }

    // Housing → New / Incomplete / Schedule
    if (_isHousingTarget(inspection, category, sub)) {
      _openHousingFor(sub);
      return;
    }

    // Hotel → New / Incomplete / Schedule
    if (_isHotelTarget(inspection, category, sub)) {
      _openHotelFor(sub);
      return;
    }

    // Nursing → Body Art → New / Incomplete
    if (_isBodyArtTarget(inspection, category, sub)) {
      _openBodyArtFor(sub);
      return;
    }

    // Nursing → Camp → New / Incomplete / Schedule
    if (_isCampTarget(inspection, category, sub)) {
      _openCampFor(sub);
      return;
    }

    // Schedule item → Food or Mobile Food schedules, by menu section
    if (_isSchedule(sub)) {
      _openSchedulesOf(_scheduleKindFor(inspection, category));
      return;
    }

    if (_isPoolIncomplete(inspection, category, sub)) {
      _openPoolIncompleteList();
      return;
    }

    if (_isPoolPermits(inspection, category, sub)) {
      _openPoolPermitList();
      return;
    }

    if (_isTobaccoIncomplete(inspection, category, sub)) {
      _openTobaccoIncompleteList();
      return;
    }

    if (_isTobaccoPermits(inspection, category, sub)) {
      _openTobaccoPermitList();
      return;
    }

    if (_isTempFoodIncomplete(inspection, category, sub)) {
      _openTempFoodIncompleteList();
      return;
    }

    if (_isTempFoodPermits(inspection, category, sub)) {
      _openTempFoodPermitList();
      return;
    }

    if (_isMobileFoodNew(inspection, category, sub)) {
      _openPermitList();
      return;
    }

    if (_isMobileFoodIncomplete(inspection, category, sub)) {
      _openIncompleteList();
      return;
    }

    if (_isFoodIncomplete(inspection, category, sub)) {
      _openFoodIncompleteList();
      return;
    }

    if (_isFoodPermits(inspection, category, sub)) {
      _openFoodPermitList();
      return;
    }

    // TODO: navigate other items based on ids, e.g.
    // if (inspection.id == 1 && category?.id == 1 && sub.id == 1) { ... }

    final path = [
      inspection.title,
      if (category != null) category.title,
      sub.title,
    ].join(' › ');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(path)));
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await _performLogout();
  }

  Future<void> _performLogout() async {
    await _voiceVM.closePanel();
    if (!mounted) return;
    await context.read<LoginViewModel>().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  // ---------------- UI ----------------

  @override
  Widget build(BuildContext context) {
    final dashboardVM = context.watch<DashboardViewModel>();

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Dashboard'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          // Manual sync: downloads permits, checklists, inspectors and
          // schedules of every inspection type again.
          IconButton(
            tooltip: _syncRunning ? 'Syncing…' : 'Sync all data',
            onPressed: _onManualSync,
            icon: _syncRunning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
          IconButton(
            icon: const Icon(Icons.event_note),
            tooltip: 'Inspection Schedules',
            onPressed: _pickSchedules,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
        ],
      ),
      floatingActionButton: _isAi
          ? ListenableBuilder(
              listenable: _voiceVM,
              builder: (context, _) => _voiceVM.isPanelOpen
                  ? const SizedBox.shrink()
                  : FloatingActionButton.extended(
                      onPressed: _voiceVM.openPanel,
                      icon: const Icon(Icons.support_agent),
                      label: const Text('AI Guide'),
                    ),
            )
          : null,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildWelcomeBox(),
                Expanded(child: _buildMenuList(dashboardVM)),
              ],
            ),
            if (_isAi)
              ListenableBuilder(
                listenable: _voiceVM,
                builder: (context, _) => _voiceVM.isPanelOpen
                    ? Positioned(
                        left: 12,
                        right: 12,
                        bottom: 12,
                        child: AIGuidePanel(vm: _voiceVM),
                      )
                    : const SizedBox.shrink(),
              ),

            // Smart loader for the API sync
            if (_syncVisible)
              Builder(builder: (context) {
                final permitVM = context.read<MobileFoodPermitViewModel>();
                final checklistVM = _checklistVM;
                final inspectorVM = _inspectorVM;
                final scheduleVM = _scheduleVM;
                final foodPermitVM = _foodPermitVM;
                final foodChecklistVM = _foodChecklistVM;
                final foodScheduleVM = _foodScheduleVM;
                return ListenableBuilder(
                  listenable: Listenable.merge([
                    permitVM,
                    checklistVM,
                    _opTypesVM,
                    inspectorVM,
                    scheduleVM,
                    foodPermitVM,
                    foodChecklistVM,
                    foodScheduleVM,
                    _tempFoodPermitVM,
                    _tempFoodChecklistVM,
                    _tempFoodScheduleVM,
                    _tobaccoPermitVM,
                    _tobaccoChecklistVM,
                    _tobaccoScheduleVM,
                    _poolPermitVM,
                    _poolChecklistVM,
                    _poolScheduleVM,
                    _campPermitVM,
                    _campChecklistVM,
                    _campScheduleVM,
                    _bodyArtPermitVM,
                    _bodyArtChecklistVM,
                    _hotelPermitVM,
                    _hotelChecklistVM,
                    _hotelScheduleVM,
                    _vacancyPermitVM,
                    _vacancyChecklistVM,
                    _vacancyScheduleVM,
                    _housingPermitVM,
                    _housingChecklistVM,
                    _housingScheduleVM,
                    _roomingPermitVM,
                    _roomingChecklistVM,
                    _roomingScheduleVM,
                    _strPermitVM,
                    _strChecklistVM,
                    _strScheduleVM,
                    _tanningPermitVM,
                    _tanningChecklistVM,
                    _tanningScheduleVM,
                    _iceRinkPermitVM,
                    _iceRinkChecklistVM,
                    _rodentDataVM,
                    _purposeVM,
                  ]),
                  builder: (context, _) => SmartSyncLoader(
                    tasks: _syncTasks(permitVM, checklistVM, inspectorVM,
                        scheduleVM, foodPermitVM, foodChecklistVM,
                        foodScheduleVM),
                    blocking: _syncBlocking,
                    isRunning: _syncRunning,
                    onRetry: _startSync,
                    onDismiss: () => setState(() => _syncVisible = false),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeBox() {
    final user = context.watch<LoginViewModel>().user;
    final firstName = user?.firstName ?? '';
    final lastName = user?.lastName ?? '';
    final initials = '${firstName.isNotEmpty ? firstName[0] : ''}'
            '${lastName.isNotEmpty ? lastName[0] : ''}'
        .toUpperCase();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E88E5), Color(0xFF1565C0)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1565C0),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Welcome,',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '$firstName $lastName'.trim(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _isAi ? Icons.auto_awesome : Icons.assignment_outlined,
                        size: 14,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        widget.mode.label,
                        style:
                            const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuList(DashboardViewModel vm) {
    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vm.errorMessage != null) {
      return Center(child: Text(vm.errorMessage!));
    }

    // Plain ListView (not .builder) so every tile is built and its
    // controller is attached – voice can open items that are off-screen.
    return ListView(
      // extra bottom space so the AI panel doesn't cover the last items
      padding: EdgeInsets.fromLTRB(16, 8, 16, _isAi ? 260 : 16),
      children: vm.menu.map((inspection) {
        final tileKey =
            _tileKeys.putIfAbsent(inspection.id, () => GlobalKey());

        return Card(
          key: tileKey,
          margin: const EdgeInsets.only(bottom: 12),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            key: ValueKey('insp_${inspection.id}'),
            controller: _inspCtrl(inspection.id),
            maintainState: true, // keep category tiles built for voice
            initiallyExpanded: vm.expandedInspectionId == inspection.id,
            onExpansionChanged: (expanded) =>
                vm.onInspectionToggled(inspection.id, expanded),
            shape: const Border(),
            leading: CircleAvatar(
              backgroundColor: Colors.blue.shade50,
              child: Icon(_icon(inspection.icon), color: Colors.blue.shade700),
            ),
            title: Text(
              inspection.title,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
            children: inspection.hasCategories
                ? inspection.categories
                    .map((cat) => _buildCategory(vm, inspection, cat))
                    .toList()
                : inspection.subCategories
                    .map((sub) => _buildSubTile(inspection, null, sub))
                    .toList(),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCategory(
    DashboardViewModel vm,
    InspectionMenu inspection,
    MenuCategory category,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: ExpansionTile(
        key: ValueKey('cat_${inspection.id}_${category.id}'),
        controller: _catCtrl(inspection.id, category.id),
        initiallyExpanded: vm.expandedInspectionId == inspection.id &&
            vm.expandedCategoryId == category.id,
        onExpansionChanged: (expanded) =>
            vm.onCategoryToggled(inspection.id, category.id, expanded),
        shape: const Border(),
        leading: Icon(_icon(category.icon), color: Colors.blueGrey),
        title: Text(
          category.title,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        children: category.subCategories
            .map((sub) => _buildSubTile(inspection, category, sub))
            .toList(),
      ),
    );
  }

  Widget _buildSubTile(
    InspectionMenu inspection,
    MenuCategory? category,
    MenuSubCategory sub,
  ) {
    return Padding(
      padding: EdgeInsets.only(left: category != null ? 32 : 16),
      child: ListTile(
        dense: true,
        leading: Icon(_icon(sub.icon), size: 20, color: Colors.grey.shade700),
        title: Text(sub.title, style: const TextStyle(fontSize: 14)),
        trailing: const Icon(Icons.chevron_right, size: 20),
        onTap: () => _onSubCategoryTap(inspection, category, sub),
      ),
    );
  }
}