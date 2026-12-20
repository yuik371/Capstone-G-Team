import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:er_link_ems/main.dart';
import 'package:er_link_ems/providers/ems_provider.dart';

void main() {
  testWidgets('119 EMS Tactical App auth, dispatch & navigation smoke test', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => EmsProvider()),
        ],
        child: const ErLinkEmsApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    // 1. Verify Tactical Login Screen
    expect(find.text('대원 로그인'), findsWidgets);
    expect(find.text('신규 대원 등록'), findsOneWidget);

    // 2. Navigate to Register Screen
    await tester.tap(find.text('신규 대원 등록'));
    await tester.pumpAndSettle();

    expect(find.text('회원가입'), findsOneWidget);
    expect(find.text('계정 등록 완료'), findsOneWidget);

    // 3. Return to Login Screen
    await tester.tap(find.text('이미 계정이 있으신가요? 로그인하기'));
    await tester.pumpAndSettle();
    expect(find.text('대원 로그인'), findsWidgets);

    // 4. Bypass Login with Quick Demo Mode
    await tester.tap(find.text('오프라인 / 데모 모드로 바로 시작'));
    await tester.pumpAndSettle();

    // 5. Verify Main Dispatch Dashboard
    expect(find.text('119 TACTICAL EMS'), findsOneWidget);
    expect(find.text('119 EMS 응급 이송 콜 관제'), findsOneWidget);
    expect(find.text('긴급 콜 발송 및 AI 병원 추천'), findsOneWidget);

    // 6. Trigger Emergency Call to Enter Split Navigation
    await tester.tap(find.text('긴급 콜 발송 및 AI 병원 추천'));
    await tester.pump(const Duration(milliseconds: 500));

    // 7. Verify Split Navigation Screen
    expect(find.text('AI 수용 적합도 추천 병원'), findsOneWidget);
    expect(find.text('병원 도착 및 환자 인계서 전송 (출동 임무 종료)'), findsOneWidget);

    // 8. Switch to Live Patient Monitor Tab
    await tester.tap(find.text('환자 생체 모니터'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('의식 수준 척도 (AVPU)'), findsOneWidget);
  });
}
