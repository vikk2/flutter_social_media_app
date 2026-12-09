class ApiConfig {
  static const String host = String.fromEnvironment(
    'API_HOST',
    defaultValue: 'weesals-MacBook-Pro.local',
  );

  static const String baseUrl = 'http://$host:9000/api/v1/mobile';

  static const String webBaseUrl = 'http://$host:3000';
}
