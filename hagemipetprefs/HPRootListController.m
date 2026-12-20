#import "HPRootListController.h"
#import <Preferences/PSSpecifier.h>
#import <CoreFoundation/CoreFoundation.h>

static NSString *const kHagemiPrefsDomain = @"com.namiu.hagemipet";
static NSString *const kHagemiNotify = @"com.namiu.hagemipet/prefsChanged";

@implementation HPRootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kHagemiPrefsDomain];
    id val = [defaults objectForKey:specifier.properties[@"key"]];
    return val ?: specifier.properties[@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = specifier.properties[@"key"];
    if (!key) return;

    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kHagemiPrefsDomain];
    [defaults setObject:value forKey:key];
    [defaults synchronize];

    NSString *path = @"/var/mobile/Library/Preferences/com.namiu.hagemipet.plist";
    NSMutableDictionary *dict = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy] ?: [NSMutableDictionary dictionary];
    dict[key] = value;
    [dict writeToFile:path atomically:YES];

    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kHagemiNotify,
        NULL,
        NULL,
        true
    );
}

- (void)openSourceRepo {
    NSURL *url = [NSURL URLWithString:@"https://github.com/KCFindstr/hagemi-pet-agy"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

@end
