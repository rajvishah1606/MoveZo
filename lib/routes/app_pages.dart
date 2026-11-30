import 'package:flutter/material.dart';
import 'package:movezo/features/drop_location/screens/DropLoactionSave.dart';
import 'package:movezo/features/language/screens/language_screen.dart';
import 'package:movezo/features/office_shifting/screens/office_shifting_company_details_screen.dart';
import 'package:movezo/features/home_shifting/screens/home_shifting_flow_screens.dart';
import 'package:movezo/features/pickup_location/screens/pickup_location_save.dart';
import 'package:movezo/features/splash/screens/splash_screen.dart';

import '../../features/dashboard/screens/dashboard_screen.dart';
import '../../features/login/screens/login_screen.dart';
import '../../features/order/screens/orders_screen.dart';
import '../../features/otp/screens/otp_screen.dart';
import '../../features/registration/screens/registration_screen.dart';
import '../../features/starting/screen/starting_screen.dart';
import '../features/livetracking/screens/epod_invoice_screen.dart';
import '../features/livetracking/screens/live_tracking_screen.dart';
import '../features/livetracking/screens/rate_trip_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';

part 'app_routes.dart';

class AppPages {
  static const initialRoute = Routes.inital;

  static Map<String, WidgetBuilder> get routes => {
    Routes.inital: (_) => const StartingScreen(),
    Routes.splash: (_) => const SplashScreen(),
    Routes.login: (_) => const LoginScreen(),
    Routes.signup: (_) => const RegistrationScreen(),
    Routes.otp: (_) => const OtpScreen(),
    Routes.dashboard: (_) => const DashboardScreen(),
    Routes.orders: (_) => const OrdersScreen(),
    Routes.language: (_) => const LanguageScreen(),
    Routes.liveTracking: (context) => const LiveTrackingScreen(),
    Routes.epodInvoice: (context) => const EpodInvoiceScreen(),
    Routes.rateTrip: (context) => const RateTripScreen(),
    Routes.pickUpLocationSave: (context) => const PickUpLoactionSave(),
    Routes.dropLocationSave: (context) => const DropLoactionSave(),
    Routes.officeShifting: (context) =>
        const OfficeShiftingCompanyDetailsScreen(),
    Routes.homeShifting: (context) => const HomeShiftingDetailsScreen(),
    Routes.notifications: (context) => const NotificationsScreen(),
  };
}
