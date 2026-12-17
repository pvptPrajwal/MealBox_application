/// Single source of truth for Firestore collection names.
/// Matches the DDD exactly. Never hardcode collection name strings
/// elsewhere in the app - always reference these constants.
class FirestorePaths {
  FirestorePaths._();

  static const String users = 'users';
  static const String providers = 'providers';
  static const String mealPlans = 'meal_plans';
  static const String orders = 'orders';
  static const String subscriptions = 'subscriptions';
  static const String payments = 'payments';
  static const String reviews = 'reviews';
  static const String saved = 'saved';
  static const String applications = 'applications';
  static const String notifications = 'notifications';
  static const String supportTickets = 'support_tickets';
  static const String categories = 'categories';
  static const String cities = 'cities';
  static const String appSettings = 'app_settings';
  static const String banners = 'banners';

  // Subcollections
  static const String providerDocuments = 'documents';
  static const String dailyMenu = 'daily_menu';
}
