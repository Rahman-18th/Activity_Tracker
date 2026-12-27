import 'package:speech_to_text/speech_to_text.dart';
import '../../../domain/repositories/speech_input_service.dart';

class DeviceSpeechInputService implements SpeechInputService {
  final SpeechToText _speech;
  bool _initialized = false;
  String? _preferredLocaleId;

  DeviceSpeechInputService({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  @override
  Future<bool> initialize() async {
    if (_initialized) {
      return _speech.isAvailable;
    }
    final available = await _speech.initialize();
    _initialized = available;
    if (available) {
      final locales = await _speech.locales();
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('id')) {
          _preferredLocaleId = locale.localeId;
          break;
        }
      }
    }
    return available;
  }

  @override
  Future<void> startListening({
    required void Function(String transcript, bool isFinal) onResult,
    void Function(String message)? onError,
  }) async {
    try {
      final ready = await initialize();
      if (!ready) {
        onError?.call('Layanan pengenalan suara tidak tersedia di perangkat ini.');
        return;
      }
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: true,
          localeId: _preferredLocaleId,
        ),
        onResult: (result) {
          onResult(result.recognizedWords, result.finalResult);
        },
      );
    } catch (err) {
      onError?.call('Gagal memulai mikrofon: $err');
    }
  }

  @override
  Future<void> stopListening() async {
    if (_speech.isListening) {
      await _speech.stop();
    }
  }

  @override
  Future<void> cancel() async {
    if (_speech.isListening) {
      await _speech.cancel();
    }
  }
}
