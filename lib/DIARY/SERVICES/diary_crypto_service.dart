import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class DiaryKeyStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureDiaryKeyStore implements DiaryKeyStore {
  final FlutterSecureStorage _storage;

  SecureDiaryKeyStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class InMemoryDiaryKeyStore implements DiaryKeyStore {
  final Map<String, String> _map = {};

  @override
  Future<String?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String value) async => _map[key] = value;

  @override
  Future<void> delete(String key) async => _map.remove(key);
}

class EncryptedPayload {
  final String ciphertext;
  final String nonce;
  final String mac;

  const EncryptedPayload({
    required this.ciphertext,
    required this.nonce,
    required this.mac,
  });
}

class DiaryCryptoService {
  static const String _saltKey = 'diary_passcode_salt_v1';
  static const String _verifierKey = 'diary_passcode_verifier_v1';
  static const String _masterKeyKey = 'diary_master_aes_key_v1';
  static const String _lockPolicyKey = 'diary_require_lock_on_open_v1';
  static const String _draftPrefix = 'diary_draft_v1_';

  final DiaryKeyStore _keyStore;
  final AesGcm _aesGcm = AesGcm.with256bits();
  final Pbkdf2 _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 50000,
    bits: 256,
  );

  SecretKey? _unlockedMasterKey;

  DiaryCryptoService([DiaryKeyStore? keyStore])
      : _keyStore = keyStore ?? SecureDiaryKeyStore();

  bool get isUnlocked => _unlockedMasterKey != null;

  void lock() {
    _unlockedMasterKey = null;
  }

  Future<bool> hasPasscode() async {
    final verifier = await _keyStore.read(_verifierKey);
    final masterKey = await _keyStore.read(_masterKeyKey);
    return verifier != null &&
        verifier.isNotEmpty &&
        masterKey != null &&
        masterKey.isNotEmpty;
  }

  Future<bool> getRequireLockOnOpen() async {
    final raw = await _keyStore.read(_lockPolicyKey);
    if (raw == null) return true;
    return raw == 'true';
  }

  Future<void> setRequireLockOnOpen(bool value) async {
    await _keyStore.write(_lockPolicyKey, value.toString());
  }

  List<int> _randomBytes(int length) {
    final rng = Random.secure();
    return List<int>.generate(length, (_) => rng.nextInt(256));
  }

  Future<List<int>> _derivePasscodeHash(String passcode, List<int> salt) async {
    final derived = await _pbkdf2.deriveKeyFromPassword(
      password: passcode,
      nonce: salt,
    );
    return await derived.extractBytes();
  }

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  Future<void> setupPasscode(String passcode) async {
    if (passcode.trim().length < 4) {
      throw ArgumentError('Passcode must be at least 4 characters.');
    }
    final salt = _randomBytes(16);
    final hash = await _derivePasscodeHash(passcode, salt);

    final existingMaster = await _keyStore.read(_masterKeyKey);
    final List<int> masterBytes = existingMaster != null
        ? base64Decode(existingMaster)
        : _randomBytes(32);

    await _keyStore.write(_saltKey, base64Encode(salt));
    await _keyStore.write(_verifierKey, base64Encode(hash));
    await _keyStore.write(_masterKeyKey, base64Encode(masterBytes));
    _unlockedMasterKey = SecretKey(masterBytes);
  }

  Future<bool> verifyAndUnlock(String passcode) async {
    final saltB64 = await _keyStore.read(_saltKey);
    final verifierB64 = await _keyStore.read(_verifierKey);
    final masterB64 = await _keyStore.read(_masterKeyKey);
    if (saltB64 == null || verifierB64 == null || masterB64 == null) {
      return false;
    }

    final salt = base64Decode(saltB64);
    final expectedHash = base64Decode(verifierB64);
    final candidateHash = await _derivePasscodeHash(passcode, salt);

    if (!_constantTimeEquals(candidateHash, expectedHash)) {
      return false;
    }

    _unlockedMasterKey = SecretKey(base64Decode(masterB64));
    return true;
  }

  Future<bool> unlockIfPolicyAllows() async {
    final requireLock = await getRequireLockOnOpen();
    if (requireLock) return false;
    final masterB64 = await _keyStore.read(_masterKeyKey);
    if (masterB64 == null) return false;
    _unlockedMasterKey = SecretKey(base64Decode(masterB64));
    return true;
  }

  Future<void> resetAllCredentials() async {
    _unlockedMasterKey = null;
    await _keyStore.delete(_saltKey);
    await _keyStore.delete(_verifierKey);
    await _keyStore.delete(_masterKeyKey);
  }

  Future<EncryptedPayload> encryptText(String plaintext) async {
    final key = _unlockedMasterKey;
    if (key == null) {
      throw StateError('Diary is locked.');
    }
    final nonce = _randomBytes(12);
    final secretBox = await _aesGcm.encrypt(
      utf8.encode(plaintext),
      secretKey: key,
      nonce: nonce,
    );
    return EncryptedPayload(
      ciphertext: base64Encode(secretBox.cipherText),
      nonce: base64Encode(secretBox.nonce),
      mac: base64Encode(secretBox.mac.bytes),
    );
  }

  Future<String> decryptPayload(EncryptedPayload payload) async {
    final key = _unlockedMasterKey;
    if (key == null) {
      throw StateError('Diary is locked.');
    }
    final secretBox = SecretBox(
      base64Decode(payload.ciphertext),
      nonce: base64Decode(payload.nonce),
      mac: Mac(base64Decode(payload.mac)),
    );
    final bytes = await _aesGcm.decrypt(secretBox, secretKey: key);
    return utf8.decode(bytes);
  }

  Future<void> saveEncryptedDraft(String date, String jsonBody) async {
    if (!isUnlocked) return;
    final encrypted = await encryptText(jsonBody);
    final packed = jsonEncode({
      'c': encrypted.ciphertext,
      'n': encrypted.nonce,
      'm': encrypted.mac,
    });
    await _keyStore.write('$_draftPrefix$date', packed);
  }

  Future<String?> loadEncryptedDraft(String date) async {
    if (!isUnlocked) return null;
    final raw = await _keyStore.read('$_draftPrefix$date');
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return await decryptPayload(
        EncryptedPayload(
          ciphertext: decoded['c'] as String,
          nonce: decoded['n'] as String,
          mac: decoded['m'] as String,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> clearDraft(String date) async {
    await _keyStore.delete('$_draftPrefix$date');
  }
}
