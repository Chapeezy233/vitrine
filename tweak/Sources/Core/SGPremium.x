#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

CORE="tweak/Sources/Core"
mkdir -p "$CORE"

cat > "$CORE/SGPremium.h" <<'EOF'
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

BOOL SGPremiumEnabled(void);
void SGPremiumSetEnabled(BOOL enabled);

NS_ASSUME_NONNULL_END
EOF

cat > "$CORE/SGPremium.x" <<'EOF'
#import "SGPremium.h"
#import "SGLog.h"

static NSString * const kSGPremiumKey = @"SGPremiumEnabled";
static BOOL g_premiumEnabled = YES;

%ctor {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:kSGPremiumKey];
    if (v != nil) g_premiumEnabled = [v boolValue];
}

BOOL SGPremiumEnabled(void) { return g_premiumEnabled; }

void SGPremiumSetEnabled(BOOL e) {
    g_premiumEnabled = e;
    [[NSUserDefaults standardUserDefaults] setBool:e forKey:kSGPremiumKey];
}

// ─── layer 1: product state ───────────────────────────────
%hook SPTPremiumService
- (BOOL)isPremium { return SGPremiumEnabled() ? YES : %orig; }
%end

%hook SPTCoreProductState
- (BOOL)isPremium { return SGPremiumEnabled() ? YES : %orig; }
%end

%hook SPTProductState
- (BOOL)isPremium { return SGPremiumEnabled() ? YES : %orig; }
%end

%hook SPTProductStateController
- (void)updateProductState:(id)state {
    %orig;
    if (!SGPremiumEnabled() || !state) return;
    @try {
        [state setValue:@"premium"         forKey:@"type"];
        [state setValue:@"pr:premium,tc:0" forKey:@"financial-product"];
        [state setValue:@"premium"         forKey:@"player-license"];
        [state setValue:@"premium"         forKey:@"streaming-rules"];
        [state setValue:@"Spotify Premium" forKey:@"name"];
    } @catch (NSException *e) {}
}
%end

// ─── layer 2: account payload rewrite ─────────────────────
%hook SPTDataLoaderService
- (void)modifyAttributes:(NSMutableDictionary<NSString *, id> *)attributes {
    %orig;
    if (!SGPremiumEnabled() || !attributes) return;
    attributes[@"type"]              = @"premium";
    attributes[@"financial-product"] = @"pr:premium,tc:0";
    attributes[@"player-license"]    = @"premium";
    attributes[@"streaming-rules"]   = @"premium";
    attributes[@"name"]              = @"Spotify Premium";
    SGLog(@"premium attributes rewritten");
}
%end

// ─── layer 3: kill the premium / upsell popups ────────────
static BOOL SGPremiumIsUpsellVC(UIViewController *vc) {
    if (!vc) return NO;
    NSString *n = NSStringFromClass([vc class]);
    return [n localizedCaseInsensitiveContainsString:@"Premium"] ||
           [n localizedCaseInsensitiveContainsString:@"Upsell"]  ||
           [n localizedCaseInsensitiveContainsString:@"FreeTier"] ||
           [n localizedCaseInsensitiveContainsString:@"Paywall"];
}

%hook PopUpPresentableContainer
- (void)presentViewController:(UIViewController *)vc
                     animated:(BOOL)animated
                   completion:(void (^)(void))completion {
    if (SGPremiumEnabled() && SGPremiumIsUpsellVC(vc)) return;
    %orig;
}
%end

%hook SPTPopupManager
- (void)presentPopup:(id)popup {
    if (!SGPremiumEnabled()) return %orig;
    NSString *n = NSStringFromClass([popup class]);
    if ([n localizedCaseInsensitiveContainsString:@"Premium"] ||
        [n localizedCaseInsensitiveContainsString:@"Upsell"]) return;
    %orig;
}
%end

// ─── layer 4: player gate ─────────────────────────────────
%hook SPTPlayerService
- (BOOL)isPremium { return SGPremiumEnabled() ? YES : %orig; }
%end
EOF

echo "== wrote SGPremium.h and SGPremium.x"

# ─── verify Makefile picks up .x ───────────────────────────
if [[ -f tweak/Makefile ]]; then
  if grep -Eq 'wildcard.*\*\.x|Sources/.*\*\.x' tweak/Makefile; then
    echo "== Makefile wildcards .x -> SGPremium.x included"
  elif grep -q 'SGPremium.x' tweak/Makefile; then
    echo "== Makefile already lists SGPremium.x"
  else
    echo "!! Makefile does not wildcard .x — add Sources/Core/SGPremium.x manually"
  fi
else
  echo "!! tweak/Makefile not found"
fi

# ─── layering check + build hint ───────────────────────────
if [[ -x scripts/check-layers.sh ]]; then
  ./scripts/check-layers.sh || true
fi

echo "== next: commit, rebuild IPA, delete old Spotify, reinstall, login free"
