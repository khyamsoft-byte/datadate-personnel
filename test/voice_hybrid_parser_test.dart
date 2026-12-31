import 'package:datetime/features/business/ai_service.dart';
import 'package:datetime/features/business/business_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('نرمال‌سازی و پارسر محلی مرحله‌ای', () {
    test('عدد گفتاری، واحد و قیمت: دو عدد دریل دویست هزار تومان', () {
      final result = AiService.parseProductStage(
        'دو عدد دریل شارژی تسکو دویست هزار تومان',
      );
      expect(result.isLowConfidence, isFalse);
      final item = result.draft!.items.single;
      expect(item.name, 'دریل شارژی تسکو');
      expect(item.qty, 2);
      expect(item.unit, 'عدد');
      expect(item.unitPrice, 200000);
    });

    test('دو تا و تومن و ی/ک عربی نرمال می‌شوند', () {
      expect(AiService.normalizePersianVoice('دويست تومن'), 'دویست تومان');
      final result = AiService.parseProductStage('دو تا شامپو ۱۸۰ تومن');
      final item = result.draft!.items.single;
      expect(item.qty, 2);
      expect(item.unit, 'عدد');
      expect(item.unitPrice, 180000);
    });

    test('واحد کیلو و قیمت میلیونی', () {
      final result = AiService.parseProductStage(
        'سه کیلو برنج یک میلیون تومان',
      );
      final item = result.draft!.items.single;
      expect(item.qty, 3);
      expect(item.unit, 'کیلو');
      expect(item.unitPrice, 1000000);
    });

    test('مشتری: عنوان و فیلر حذف، نام می‌ماند', () {
      final result = AiService.parseCustomerStage('برای آقای علی رضایی');
      expect(result.draft!.customerName, 'علی رضایی');
      expect(result.isLowConfidence, isFalse);
    });

    test('مشتری: شماره موبایل', () {
      final result = AiService.parseCustomerStage('۰۹۱۲۱۲۳۴۵۶۷');
      expect(result.draft!.customerName, '09121234567');
      expect(result.confidence, greaterThan(.9));
    });

    test('نام تنها بدون تعداد/قیمت کم‌اطمینان است', () {
      final result = AiService.parseProductStage('دریل');
      expect(result.isLowConfidence, isTrue);
    });
  });

  group('مسیریابی ابری فقط در ابهام', () {
    const enabled = AiSettings(enabled: true);
    const disabled = AiSettings(enabled: false);

    test('پارس مطمئن محلی مدل ابری را صدا نمی‌زند', () async {
      var calls = 0;
      final result = await AiService.parseVoiceStageHybrid(
        transcript: 'دو عدد دریل شارژی تسکو دویست هزار تومان',
        stage: VoiceParseStage.product,
        settings: enabled,
        apiKey: 'test-key',
        askOverride:
            ({
              required settings,
              required apiKey,
              required prompt,
              required system,
            }) async {
              calls++;
              return '{}';
            },
      );
      expect(calls, 0);
      expect(result.usedCloudAi, isFalse);
      expect(result.draft!.items.single.unitPrice, 200000);
    });

    test('مبهم + سوییچ روشن + کلید: JSON سخت‌گیرانه مدل', () async {
      var calls = 0;
      final result = await AiService.parseVoiceStageHybrid(
        transcript: 'دریل',
        stage: VoiceParseStage.product,
        settings: enabled,
        apiKey: 'test-key',
        askOverride:
            ({
              required settings,
              required apiKey,
              required prompt,
              required system,
            }) async {
              calls++;
              expect(prompt, contains('"product"'));
              return '{"product":"دریل شارژی","quantity":2,"unit":"عدد","price":500000}';
            },
      );
      expect(calls, 1);
      expect(result.usedCloudAi, isTrue);
      expect(result.draft!.items.single.name, 'دریل شارژی');
      expect(result.draft!.items.single.qty, 2);
      expect(result.draft!.items.single.unitPrice, 500000);
    });

    test('مبهم ولی سوییچ خاموش یا بدون کلید: فقط محلی', () async {
      var calls = 0;
      Future<String> fake({
        required AiSettings settings,
        required String? apiKey,
        required String prompt,
        required String system,
      }) async {
        calls++;
        return '{}';
      }

      final off = await AiService.parseVoiceStageHybrid(
        transcript: 'دریل',
        stage: VoiceParseStage.product,
        settings: disabled,
        apiKey: 'test-key',
        askOverride: fake,
      );
      final noKey = await AiService.parseVoiceStageHybrid(
        transcript: 'دریل',
        stage: VoiceParseStage.product,
        settings: enabled,
        apiKey: null,
        askOverride: fake,
      );
      expect(calls, 0);
      expect(off.usedCloudAi, isFalse);
      expect(noKey.usedCloudAi, isFalse);
    });

    test('JSON نامعتبر/خارج از بازه مدل رد و محلی برمی‌گردد', () async {
      final result = await AiService.parseVoiceStageHybrid(
        transcript: 'دریل',
        stage: VoiceParseStage.product,
        settings: enabled,
        apiKey: 'test-key',
        askOverride:
            ({
              required settings,
              required apiKey,
              required prompt,
              required system,
            }) async =>
                '{"product":"دریل","quantity":-5,"unit":"عدد","price":100}',
      );
      expect(result.usedCloudAi, isFalse);
      expect(result.draft!.items.single.name, 'دریل');
    });
  });
}
