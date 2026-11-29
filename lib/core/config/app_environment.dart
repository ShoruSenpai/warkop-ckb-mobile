enum AppEnvironment {
  development,
  production;

  static AppEnvironment parse(String value) {
    return switch (value.trim().toLowerCase()) {
      'development' => AppEnvironment.development,
      'production' => AppEnvironment.production,
      _ => throw FormatException('Unsupported APP_ENV value.'),
    };
  }
}
