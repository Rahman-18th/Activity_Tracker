abstract interface class SpeechInputService {
  Future<bool> initialize();
  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(String message)? onError,
  });
  Future<void> stopListening();
  Future<void> cancel();
}
