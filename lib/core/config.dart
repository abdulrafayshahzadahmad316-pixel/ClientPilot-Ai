import 'package:flutter/foundation.dart' show kReleaseMode;

class AppConfig {
  AppConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://udhzoqvzmpygvssthtla.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_o-3kO1Y2ltkbXuI2j_VIeA_c6bvW3pN',
  );

  // Hugging Face (FLUX image generation)
  static const String hfApiToken = String.fromEnvironment(
    'HF_API_TOKEN',
    defaultValue: '',
  );

  static const String appName = 'Audopix';
  static const String appTagline = 'Discover & download premium assets';

  // Pricing
  static const double pricePerImage = 2.0;
  static const String currencySymbol = '₹';
  static const String currencyCode = 'INR';

  // Limits
  static const int dailyDownloadLimitFree = 3;
  static const int dailyDownloadLimitPro = 50;
  static const int dailyDownloadLimitBusiness = 200;
  static const int aiGenerationCreditCost = 1;
  static const int referralBonusDownloads = 5;

  // Referral
  static const String referralBaseUrl = 'https://audopix.netlify.app';

  // Subscription tiers
  static const double starterProPrice = 299;
  static const double businessProPrice = 999;

  static bool get isDebug => !kReleaseMode;
}
