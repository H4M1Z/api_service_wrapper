import 'package:api_service_wrapper/api_service_wrapper.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class MockAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions) onRequest;

  MockAdapter(this.onRequest);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream, Future? cancelFuture) async {
    return onRequest(options);
  }
}

void main() {
  group('ApiService Tests', () {
    late ApiService api;

    setUp(() {
      api = ApiService(baseUrl: "https://fakeapi.com");
    });

    test('GET request returns mocked response', () async {
      api.dio.httpClientAdapter = MockAdapter((options) {
        return ResponseBody.fromString(
          '{"message": "success"}',
          200,
          headers: {
            Headers.contentTypeHeader: ["application/json"],
          },
        );
      });

      final response = await api.get("/test");
      expect(response.data, containsPair("message", "success"));
    });

    test('GET request throws ApiException on error', () async {
      api.dio.httpClientAdapter = MockAdapter((options) {
        return ResponseBody.fromString(
          '{"error": "Not Found"}',
          404,
          headers: {
            Headers.contentTypeHeader: ["application/json"],
          },
        );
      });

      expect(() async => await api.get("/missing"), throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 404)));
    });
  });
}
