#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <notify.h>
#import "Sources/HagemiOverlayController.h"
#import "Sources/HagemiPrefs.h"
#import "Sources/HagemiLog.h"

static int gLockToken = 0;

static void HagemiPrefsChangedCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    HagemiLog(@"Darwin notify: prefsChanged");
    [[HagemiOverlayController sharedController] reloadPreferences];
}

static void HagemiLockStateCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    uint64_t state = 0;
    if (gLockToken != 0) {
        notify_get_state(gLockToken, &state);
    }
    [[HagemiOverlayController sharedController] setLockScreenActive:(state != 0)];
}

%hook SpringBoard

- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    HagemiLog(@"SpringBoard applicationDidFinishLaunching called");
    @try {
        notify_register_check("com.apple.springboard.lockstate", &gLockToken);
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            NULL,
            HagemiLockStateCallback,
            CFSTR("com.apple.springboard.lockstate"),
            NULL,
            CFNotificationSuspensionBehaviorDeliverImmediately
        );
        HagemiOverlayController *ctrl = [HagemiOverlayController sharedController];
        [ctrl performSelector:@selector(installOnActiveScene) withObject:nil afterDelay:4.0];
        HagemiLog(@"Scheduled installOnActiveScene after 4.0s");
    } @catch (NSException *ex) {
        HagemiLog(@"applicationDidFinishLaunching EXCEPTION: %@", ex);
    }
}

%end

%ctor {
    HagemiLog(@"=== HagemiPet 1.0.2 ctor loaded pid=%d proc=%@ iOS=%@ ===",
              getpid(), [NSProcessInfo processInfo].processName, [UIDevice currentDevice].systemVersion);
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        HagemiPrefsChangedCallback,
        (__bridge CFStringRef)kHagemiPrefsChangedNotification,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );
}
