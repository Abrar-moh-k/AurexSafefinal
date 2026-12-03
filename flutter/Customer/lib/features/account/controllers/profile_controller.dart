import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../models/account_model.dart';
import '../services/account_service.dart';

enum ProfileStatus { initial, loading, saving, error, success }

class ProfileController extends ChangeNotifier {
  ProfileController({AccountService? service}) : _service = service ?? AccountService();

  final AccountService _service;
  ProfileStatus status = ProfileStatus.initial;
  CustomerProfileModel? profile;
  PlatformFile? pickedImage;
  String? errorMessage;
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();

  bool isVerifying = false;

  bool get isLoading => status == ProfileStatus.loading;
  bool get isSaving => status == ProfileStatus.saving;

  Future<void> load() async {
    status = ProfileStatus.loading;
    errorMessage = null;
    notifyListeners();
    try {
      profile = await _service.fetchProfile();
      _fillControllers();
      status = ProfileStatus.success;
    } on ApiException catch (error) {
      status = ProfileStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ProfileStatus.error;
      errorMessage = 'تعذر تحميل حسابك.';
    }
    notifyListeners();
  }

  void _fillControllers() {
    final user = profile!.user;
    nameController.text = user.name;
    emailController.text = user.email;
    phoneController.text = user.phone ?? '';
  }

  /// Saves the display name only.
  ///
  /// Email and phone cannot be changed from here: the backend requires an
  /// ownership code (`sendContactCode` + `confirmContactCode`), so a stolen
  /// session can never silently move the account to another address.
  Future<bool> saveProfile() async {
    final name = nameController.text.trim();
    if (name.length < 2) {
      errorMessage = 'أدخل اسمًا صحيحًا (حرفان على الأقل).';
      status = ProfileStatus.error;
      notifyListeners();
      return false;
    }

    status = ProfileStatus.saving;
    errorMessage = null;
    notifyListeners();
    try {
      profile = await _service.updateProfile(
        name: name,
        email: profile?.user.email ?? '',
        phone: profile?.user.phone ?? '',
      );
      _fillControllers();
      status = ProfileStatus.success;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      status = ProfileStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ProfileStatus.error;
      errorMessage = 'تعذر حفظ بيانات الحساب.';
    }
    notifyListeners();
    return false;
  }

  /// Requests an ownership code for a new email/phone value.
  Future<ContactVerificationResult?> sendContactCode({
    required String channel,
    required String value,
    required String password,
  }) async {
    if (value.trim().isEmpty) {
      errorMessage = channel == 'email' ? 'أدخل البريد الإلكتروني الجديد.' : 'أدخل رقم الهاتف الجديد.';
      notifyListeners();
      return null;
    }
    if (password.isEmpty) {
      errorMessage = 'أدخل كلمة المرور لتأكيد العملية.';
      notifyListeners();
      return null;
    }

    isVerifying = true;
    errorMessage = null;
    notifyListeners();
    try {
      final result = await _service.requestContactVerification(
        channel: channel,
        value: value,
        password: password,
      );
      isVerifying = false;
      notifyListeners();
      return result;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = 'تعذر إرسال رمز التحقق.';
    }
    isVerifying = false;
    notifyListeners();
    return null;
  }

  /// Confirms the code; the server applies the value only on success.
  Future<bool> confirmContactCode({required String channel, required String code}) async {
    if (code.trim().length != 6) {
      errorMessage = 'رمز التحقق يتكون من 6 أرقام.';
      notifyListeners();
      return false;
    }

    isVerifying = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.confirmContactVerification(channel: channel, code: code);
      profile = await _service.fetchProfile();
      _fillControllers();
      isVerifying = false;
      status = ProfileStatus.success;
      notifyListeners();
      return true;
    } on ApiException catch (error) {
      errorMessage = error.message;
    } catch (_) {
      errorMessage = 'تعذر تأكيد رمز التحقق.';
    }
    isVerifying = false;
    notifyListeners();
    return false;
  }

  Future<void> pickImage() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: false);
    if (result?.files.single.path == null) return;
    pickedImage = result!.files.single;
    status = ProfileStatus.saving;
    notifyListeners();
    try {
      profile = await _service.uploadProfileImage(pickedImage!.path!);
      pickedImage = null;
      status = ProfileStatus.success;
    } on ApiException catch (error) {
      status = ProfileStatus.error;
      errorMessage = error.message;
    } catch (_) {
      status = ProfileStatus.error;
      errorMessage = 'تعذر تحديث الصورة.';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    super.dispose();
  }
}
