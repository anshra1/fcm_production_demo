abstract class TokenRepository {
  Future<String?> getToken();
  Future<void> saveTokenToBackend(String token, String userId);
  Future<void> deleteTokenFromBackend(String token, String userId);
  Stream<String> get onTokenRefresh;
}
