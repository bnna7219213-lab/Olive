class ApiConfig {
  static const String baseUrl = 'http://localhost:3000/api';
  
  static Map<String, String> headers(String? token) {
    return {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }
}
