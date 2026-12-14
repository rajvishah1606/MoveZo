class CommonImages {
  static const assets = "assets/images";

  static const ss1 = "$assets/ss1.png";
  static const ss2 = "$assets/ss2.png";
  static const ss3 = "$assets/ss3.png";
  static const movzologo = "$assets/movzologo.png";
  static const shipmentVehicle = "$assets/shipment_vehicle.svg";
  static const shipmentGoods = "$assets/shipment_goods.svg";
  static const shipmentWeight = "$assets/shipment_weight.svg";
  static const shipmentLoader = "$assets/shipment_loader.svg";
  static const shipmentHandling = "$assets/shipment_handling.svg";
  static const home = "$assets/home.svg";
  static const homeselected = "$assets/homeselected.svg";
  static const order = "$assets/order.svg";
  static const orderselected = "$assets/orderselected.svg";
  static const profile = "$assets/profile.svg";
  static const profileselected = "$assets/profileselected.svg";
  static const support = "$assets/support.svg";
  static const banner3 = "$assets/banner3.png";

  static const vehicleCycle = "$assets/vehicles/cycle.png";
  static const vehicleBike = "$assets/vehicles/bike.png";
  static const vehicleMiniTruck = "$assets/vehicles/mini_truck.png";
  static const vehicleThreeWheeler = "$assets/three_wheeler.png";
  static const vehiclePickupTruck = "$assets/vehicles/pickup_truck.png";
  static const savingsTruck = "$assets/office_shifting/quote_instant.png";
  static const map_icon = "$assets/map_icon.png";
  static const GPS_icon = "$assets/GPS_icon.png";
  static const homeQuoteInstant = "$assets/home_shifting/quote_instant.png";
  static const homeQuoteBids = "$assets/home_shifting/quote_bids.png";
  static const razorpay = "$assets/home_shifting/razorpay.png";
  static const search_icon = "$assets/search.png";
  static const calendar_icon = "$assets/calendar.png";
  static const chat_Square = "$assets/chat_Square.png";
  static const phone = "$assets/Phone.png";
  static const user = "$assets/User.png";
  static const smart_return = "$assets/smart_return.png";
  static const echo = "$assets/echo.png";
  static const capacity_share = "$assets/capacity_share.png";
  static const loader_person = "$assets/loader_person.png";
  static const protect_shipment = "$assets/protect_shipment.png";
  static const appBarArrowLeft = "$assets/office_shifting/arrow_left.svg";
  static const phone_Rounded = "$assets/phone_Rounded.png";
  static const chat_Dots = "$assets/chat_Dots.png";
  static const share = "$assets/share.png";
  static const epod = "$assets/epod.png";
  static const sos = "$assets/sos.png";
  static const clock_Circle = "$assets/clock_Circle.png";
  static const packing_icon = "$assets/packing_icon.png";
  static const Home = "$assets/Home.png";
  static const office = "$assets/office.png";
  static const addressHome = Home;
  static const addressOffice = office;
  static const addressOther = map_Point;

  /// Saved-address label icon for an [AddressType] name or a stored label
  /// (`home`, `office`, anything else is Other).
  static String addressIcon(String type) => switch (type.trim().toLowerCase()) {
    'home' => addressHome,
    'office' => addressOffice,
    _ => addressOther,
  };
  static const support_services = "$assets/support_services.png";
  static const On_time_Delivery = "$assets/On_time_Delivery.png";
  static const rupees = "$assets/rupees.png";
  static const scan = "$assets/Scan.png";
  static const cancelAlert = "$assets/cancel_alert.png";
  static const cancelShipment = "$assets/cancel_shipment.png";
  static const locationGreen = "$assets/location_green.png";
  static const waitingClockTime = "$assets/waiting_clock_time.png";
  static const payViaRupee = "$assets/payviaRuppe.png";
  static const Smart_Logistics = "$assets/Smart_Logistics.png";
  static const notification = "$assets/notification.png";
  static const editPen = "$assets/editPen.png";
  static const addImage = "$assets/Add.png";
  static const clear = "$assets/clear.png";
  static const promoGift = "$assets/promo_gift.png";
  static const gstin = "$assets/gstin.png";
  static const termsCondition = "$assets/termsCondition.png";
  static const language = "$assets/language.png";
  static const logout = "$assets/logout.png";
  static const map_Point = "$assets/map_Point.png";
  static const privacyPolicy = "$assets/privacyPolicy.png";
  static const Workstations = "$assets/Workstations.png";
  static const Seats = "$assets/Seats.png";
  static const Server = "$assets/Server.png";
  static const Heavy_Assets = "$assets/Heavy_Assets.png";
  static const Bed = "$assets/Bed.png";
  static const Cupboard = "$assets/Cupboard.png";
  static const table = "$assets/table.png";
  static const Fridge = "$assets/Fridge.png";

  // Help & Support
  static const helpSupportBanner = "assets/help_supportBanner.png";
  static const ticket = "$assets/Ticket.png";
  static const referral = "$assets/Refral.png";
  static const referEarn = "$assets/Reeral_earn.png";
  static const bookingsOrders = "$assets/Bookings_Orders.png";
  static const paymentWallet = "$assets/payment_wallet.png";
  static const vehicleDocuments = "$assets/Vehicle_Documents.png";
  static const damageClaim = "$assets/damage_claim.png";
  static const others = "$assets/others.png";
  static const bookingOrderBanner = "$assets/booking_order_banner.png";
  static const supportRequestBanner = "$assets/support_request_banner.png";
  static const raiseQueryBanner = "$assets/raise_query_banner.png";
  static const restrictedBanner = "$assets/restricted_banner.png";
  static const requestSubmittedBanner = "$assets/request_Submited_banner.png";

  static const applyCoupon = 'assets/images/apply_coupon.png';
  static const couponBackground = 'assets/images/coupon_bg.png';

  /// Foot of Home (Figma iPhone 17-187).
  static const letsMoveBanner = '$assets/lets_move_banner.webp';
}
