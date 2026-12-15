#import "SGPremium.h"
#import "SGFlagForce.h"
#import "SGLog.h"

static BOOL g_premiumEnabled = YES;

BOOL SGPremiumEnabled(void) { return g_premiumEnabled; }
void SGPremiumSetEnabled(BOOL e) { g_premiumEnabled = e; }

%hook SPTPremiumService

- (BOOL)isPremium {
    if (!SGPremiumEnabled()) return %orig;
    return YES;
}

%end

%hook SPTDataLoaderService

- (void)modifyAttributes:(NSMutableDictionary<NSString *, id> *)attributes {
    %orig;
    if (!SGPremiumEnabled()) return;

    attributes[@"type"]              = @"premium";
    attributes[@"financial-product"] = @"pr:premium,tc:0";
    attributes[@"name"]              = @"Spotify Premium";

    SGLog(@"premium attributes rewritten");
}

%end

%hook SPTCoreProductState

- (BOOL)isPremium {
    if (!SGPremiumEnabled()) return %orig;
    return YES;
}

%end

%hook SPTProductStateController

- (void)updateProductState:(id)state {
    %orig;
    if (!SGPremiumEnabled() || !state) return;

    @try {
        [state setValue:@"premium"         forKey:@"type"];
        [state setValue:@"pr:premium,tc:0" forKey:@"financial-product"];
        [state setValue:@"Spotify Premium" forKey:@"name"];
    } @catch (NSException *e) {
    }
}

%end
