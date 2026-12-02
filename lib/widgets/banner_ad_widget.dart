import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../services/admob_service.dart';
import '../services/premium_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

class BannerAdWidget extends StatefulWidget {
  const BannerAdWidget({super.key});

  @override
  State<BannerAdWidget> createState() => _BannerAdWidgetState();
}

class _BannerAdWidgetState extends State<BannerAdWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadAd();
    // CRITICAL: listen to PremiumService so that when a rewarded-ad trial
    // is granted (or any premium state change), this widget immediately
    // disposes the loaded banner ad AND hides itself via setState.
    // Without this listener, the banner stays visible on the current
    // screen until the user navigates away and back.
    PremiumService().addListener(_onPremiumChanged);
    // ALSO listen to AdMobService.adRemovalNotifier so that when the user
    // earns a 1-hour ad-removal reward (via rewarded ad), this widget
    // immediately hides the banner. Without this, the banner stays
    // visible even after the user has earned ad-free time.
    AdMobService.adRemovalNotifier.addListener(_onAdRemovalChanged);
  }

  void _onPremiumChanged() {
    if (!mounted) return;
    if (PremiumService().isPremium) {
      // Premium just activated — dispose the banner ad to free memory
      // and hide the widget.
      _bannerAd?.dispose();
      _bannerAd = null;
      setState(() => _isLoaded = false);
    } else {
      // Premium just deactivated — reload the banner ad so it shows.
      if (_bannerAd == null) _loadAd();
    }
  }

  void _onAdRemovalChanged() {
    if (!mounted) return;
    if (AdMobService.isAdRemovalActive) {
      // Ad-removal just activated — dispose banner, hide widget
      debugPrint('BannerAdWidget: ad-removal activated, hiding banner');
      _bannerAd?.dispose();
      _bannerAd = null;
      setState(() => _isLoaded = false);
    } else {
      // Ad-removal just expired — reload banner
      debugPrint('BannerAdWidget: ad-removal expired, reloading banner');
      if (_bannerAd == null) _loadAd();
    }
  }

  void _loadAd() {
    if (!AdMobService.isInitialized) {
      // Try again in 2 seconds if AdMob not ready yet
      Future.delayed(const Duration(seconds: 2), _loadAd);
      return;
    }

    // Don't load ad if user is premium OR ad-removal is active
    if (!AdMobService.shouldShowAds) return;

    _bannerAd = BannerAd(
      adUnitId: AdMobService.bannerAdUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (_) {
          debugPrint('BannerAd: loaded successfully');
          if (mounted) {
            setState(() {
              _isLoaded = true;
            });
          }
        },
        onAdFailedToLoad: (ad, err) {
          debugPrint('BannerAd: failed to load: ${err.message}');
          ad.dispose();
        },
      ),
    );
    _bannerAd?.load();
  }

  @override
  void dispose() {
    PremiumService().removeListener(_onPremiumChanged);
    AdMobService.adRemovalNotifier.removeListener(_onAdRemovalChanged);
    _bannerAd?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Use ValueListenableBuilder so this widget rebuilds immediately
    // whenever the ad-removal state changes — even if no parent rebuilds.
    return ValueListenableBuilder<bool>(
      valueListenable: AdMobService.adRemovalNotifier,
      builder: (context, adRemovalActive, _) {
        // Premium users never see banner ads
        // Also hide if 1-hour ad removal is active
        if (PremiumService().isPremium || adRemovalActive) {
          return const SizedBox.shrink();
        }
        if (!_isLoaded || _bannerAd == null) {
          return const SizedBox(height: 50);
        }
        return SizedBox(
          width: double.infinity,
          height: 50,
          child: AdWidget(ad: _bannerAd!),
        );
      },
    );
  }
}

/// Banner ad wrapper for use as a Scaffold's `bottomNavigationBar`.
///
/// Edge-to-edge is enabled in main.dart, and Flutter's Scaffold does NOT
/// auto-pad a *custom* bottomNavigationBar widget with the system nav-bar
/// inset (only Material's own NavigationBar/BottomAppBar do that internally).
/// A plain [BannerAdWidget] in `bottomNavigationBar` therefore renders behind
/// the 3-button system navigation bar. This wrapper adds the system nav-bar
/// inset as bottom padding so the ad (and any hidden/empty placeholder state)
/// always clears it. Use [BannerAdWidget] directly for non-bottom placements
/// (e.g. the top banner in the main Scaffold body).
class BottomBannerAd extends StatelessWidget {
  const BottomBannerAd({super.key});

  @override
  Widget build(BuildContext context) {
    // viewPadding is the raw system inset — never modified by Scaffold's
    // MediaQuery, so this is reliable inside the bottomNavigationBar slot.
    final double bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: const BannerAdWidget(),
    );
  }
}
