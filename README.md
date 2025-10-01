Api Service Wrapper

A lightweight and customizable API service wrapper built on top of Dio.

This package helps you handle common networking tasks such as authentication, token refresh, caching, logging, and retries without repeating boilerplate code.

✨ Features

✅ Attach access tokens automatically via tokenProvider

🔄 Auto refresh expired tokens with refreshTokenHandler

♻️ Retry failed requests with exponential backoff

📦 Built-in caching using dio_cache_interceptor

🪵 Optional logging of requests & responses

❌ Throws a clean ApiException for easy error handling


📦 Installation

Add this to your pubspec.yaml:

dependencies:
  api_service_wrapper: ^0.0.1


Then run:

flutter pub get


🚀 Usage

import 'package:api_service_wrapper/api_service_wrapper.dart';

void main() async {
  final api = ApiService(
    baseUrl: "https://jsonplaceholder.typicode.com",
    tokenProvider: () async => "your-access-token",
    refreshTokenHandler: () async => "new-access-token",
    addLogging: true,
  );

  try {
    final response = await api.get("/posts/1");
    print("Response data: ${response.data}");
  } on ApiException catch (e) {
    print("API failed: $e");
  }
}


🧪 Error Handling

try {
  final response = await api.get("/users");
} on ApiException catch (e) {
  print("Error: ${e.message} (code: ${e.statusCode})");
}


📜 Changelog

See CHANGELOG.md for release notes.

📄 License

This project is licensed under the MIT License.

