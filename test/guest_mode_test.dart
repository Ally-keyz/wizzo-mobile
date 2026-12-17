import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/l10n.dart';

import 'package:wizzo_market/core/routing/app_router.dart';
import 'package:wizzo_market/core/storage/app_prefs.dart';
import 'package:wizzo_market/core/theme/app_theme.dart';
import 'package:wizzo_market/features/auth/presentation/login_screen.dart';
import 'package:wizzo_market/features/auth/providers/auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('guest browsing routes', () {
    test('public marketplace pages stay open to guests', () {
      expect(isGuestAllowedPath('/home'), isTrue);
      expect(isGuestAllowedPath('/categories'), isTrue);
      expect(isGuestAllowedPath('/search'), isTrue);
      expect(isGuestAllowedPath('/browse/electronics'), isTrue);
      expect(isGuestAllowedPath('/product/p1'), isTrue);
      expect(isGuestAllowedPath('/shop/my-store'), isTrue);
      expect(isGuestAllowedPath('/sellers/nearby'), isTrue);
      expect(isGuestAllowedPath('/second-hand'), isTrue);
      expect(isGuestAllowedPath('/deals/all'), isTrue);
      expect(isGuestAllowedPath('/seller/verification'), isTrue);
    });

    test('account, cart, chat and selling routes require sign-in', () {
      expect(isGuestAllowedPath('/account'), isFalse);
      expect(isGuestAllowedPath('/cart'), isFalse);
      expect(isGuestAllowedPath('/checkout'), isFalse);
      expect(isGuestAllowedPath('/notifications'), isFalse);
      expect(isGuestAllowedPath('/wishlist'), isFalse);
      expect(isGuestAllowedPath('/orders'), isFalse);
      expect(isGuestAllowedPath('/order/abc'), isFalse);
      expect(isGuestAllowedPath('/messages'), isFalse);
      expect(isGuestAllowedPath('/conversation/c1'), isFalse);
      expect(isGuestAllowedPath('/seller'), isFalse);
      expect(isGuestAllowedPath('/seller/products'), isFalse);
      expect(isGuestAllowedPath('/edit-profile'), isFalse);
    });
  });

  test('continueAsGuest enters guest browsing and persists the choice', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(authControllerProvider);
    await Future<void>.delayed(Duration.zero);

    await container.read(authControllerProvider.notifier).continueAsGuest();

    final state = container.read(authControllerProvider);
    expect(state.isSignedIn, isFalse);
    expect(state.isGuest, isTrue);
    expect(state.browsingAsGuest, isTrue);
    expect(await AppPrefs.guestMode(), isTrue);
  });

  testWidgets('login screen offers Continue as Guest', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: localizedApp(const LoginScreen(), theme: buildLightTheme()),
      ),
    );
    await tester.pump();

    expect(find.text('Continue as Guest'), findsOneWidget);
  });
}
