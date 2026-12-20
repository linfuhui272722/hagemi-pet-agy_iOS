#import "HagemiPrefs.h"
#import "HagemiLog.h"
#if __has_include(<rootless.h>)
#import <rootless.h>
#else
#define ROOT_PATH_NS(path) ([@"/var/jb" stringByAppendingString:(path)])
#endif

NSString *const kHagemiPrefsDomain = @"com.namiu.hagemipet";
NSString *const kHagemiPrefsChangedNotification = @"com.namiu.hagemipet/prefsChanged";

static NSString *const kRuntimeStateSuite = @"com.namiu.hagemipet.runtime";
static HagemiPrefs *gSharedPrefs = nil;

@implementation HagemiPrefs

+ (instancetype)sharedPrefs {
    @synchronized(self) {
        if (!gSharedPrefs) {
            gSharedPrefs = [[HagemiPrefs alloc] init];
        }
    }
    return gSharedPrefs;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self reload];
        [self loadRuntimeState];
    }
    return self;
}

- (NSString *)prefsPlistPath {
    NSString *mobilePath = @"/var/mobile/Library/Preferences/com.namiu.hagemipet.plist";
    NSString *jbPath = ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.namiu.hagemipet.plist");
    NSFileManager *fm = [NSFileManager defaultManager];
    if ([fm fileExistsAtPath:mobilePath]) return mobilePath;
    if ([fm fileExistsAtPath:jbPath]) return jbPath;
    return mobilePath;
}

- (NSDictionary *)loadRawDict {
    NSMutableDictionary *merged = [NSMutableDictionary dictionary];
    NSString *jbPath = ROOT_PATH_NS(@"/var/mobile/Library/Preferences/com.namiu.hagemipet.plist");
    NSDictionary *jbDict = [NSDictionary dictionaryWithContentsOfFile:jbPath];
    if (jbDict) [merged addEntriesFromDictionary:jbDict];

    NSString *mobilePath = @"/var/mobile/Library/Preferences/com.namiu.hagemipet.plist";
    NSDictionary *mobileDict = [NSDictionary dictionaryWithContentsOfFile:mobilePath];
    if (mobileDict) [merged addEntriesFromDictionary:mobileDict];

    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kHagemiPrefsDomain];
    NSDictionary *udDict = [defaults dictionaryRepresentation];
    NSArray *keys = @[@"enabled", @"outfitMode", @"language", @"petHeight", @"petOpacity",
                      @"showOnLockScreen", @"enableSpeechBubbles", @"enableVoice", @"enableIdleVignettes",
                      @"enableParticles", @"geminiAPIKey", @"geminiModel", @"geminiBaseURL"];
    for (NSString *k in keys) {
        if (udDict[k] != nil && merged[k] == nil) {
            merged[k] = udDict[k];
        }
    }
    return merged;
}

- (void)reload {
    NSDictionary *dict = [self loadRawDict];
    BOOL isPad = ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad);

    self.enabled = dict[@"enabled"] ? [dict[@"enabled"] boolValue] : YES;
    self.outfitMode = [dict[@"outfitMode"] isKindOfClass:[NSString class]] ? dict[@"outfitMode"] : @"winter";
    self.language = [dict[@"language"] isKindOfClass:[NSString class]] ? dict[@"language"] : @"zhs";

    CGFloat defaultHeight = isPad ? 156.0 : 124.0;
    CGFloat h = dict[@"petHeight"] ? [dict[@"petHeight"] doubleValue] : defaultHeight;
    self.petHeight = MAX(80.0, MIN(240.0, h));

    CGFloat op = dict[@"petOpacity"] ? [dict[@"petOpacity"] doubleValue] : 1.0;
    self.petOpacity = MAX(0.3, MIN(1.0, op));

    self.showOnLockScreen = dict[@"showOnLockScreen"] ? [dict[@"showOnLockScreen"] boolValue] : NO;
    self.enableSpeechBubbles = dict[@"enableSpeechBubbles"] ? [dict[@"enableSpeechBubbles"] boolValue] : YES;
    self.enableVoice = dict[@"enableVoice"] ? [dict[@"enableVoice"] boolValue] : YES;
    self.enableIdleVignettes = dict[@"enableIdleVignettes"] ? [dict[@"enableIdleVignettes"] boolValue] : YES;
    self.enableParticles = dict[@"enableParticles"] ? [dict[@"enableParticles"] boolValue] : YES;

    self.geminiAPIKey = [dict[@"geminiAPIKey"] isKindOfClass:[NSString class]] ? dict[@"geminiAPIKey"] : @"";
    NSString *model = [dict[@"geminiModel"] isKindOfClass:[NSString class]] ? dict[@"geminiModel"] : @"";
    self.geminiModel = model.length > 0 ? model : @"gemini-2.5-flash";
    NSString *base = [dict[@"geminiBaseURL"] isKindOfClass:[NSString class]] ? dict[@"geminiBaseURL"] : @"";
    self.geminiBaseURL = base.length > 0 ? base : @"https://generativelanguage.googleapis.com";
}

- (void)setValue:(id)value forPrefKey:(NSString *)key {
    if (!key) return;
    NSString *path = [self prefsPlistPath];
    NSMutableDictionary *dict = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy] ?: [NSMutableDictionary dictionary];
    if (value) dict[key] = value;
    else [dict removeObjectForKey:key];
    [dict writeToFile:path atomically:YES];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kHagemiPrefsDomain];
    [defaults setObject:value forKey:key];
    [defaults synchronize];
    [self reload];
}

- (void)loadRuntimeState {
    NSUserDefaults *rt = [[NSUserDefaults alloc] initWithSuiteName:kRuntimeStateSuite];
    if ([rt objectForKey:@"savedXRatio"]) {
        self.savedXRatio = [rt doubleForKey:@"savedXRatio"];
        self.savedYRatio = [rt doubleForKey:@"savedYRatio"];
    } else {
        self.savedXRatio = 0.84;
        self.savedYRatio = 0.78;
    }
    self.savedDockSide = [rt stringForKey:@"savedDockSide"];
    self.hiddenUntil = [rt doubleForKey:@"hiddenUntil"];

    self.affinityPoints = [rt objectForKey:@"affinityPoints"] ? MAX(0, [rt integerForKey:@"affinityPoints"]) : 10;
    self.hungerLevel    = [rt objectForKey:@"hungerLevel"]    ? MAX(0, MIN(250, [rt integerForKey:@"hungerLevel"])) : 80;
    self.moodLevel      = [rt objectForKey:@"moodLevel"]      ? MAX(0, MIN(100, [rt integerForKey:@"moodLevel"])) : 78;
    self.energyLevel    = [rt objectForKey:@"energyLevel"]    ? MAX(0, MIN(100, [rt integerForKey:@"energyLevel"])) : 90;
    self.autoWanderEnabled = [rt objectForKey:@"autoWanderEnabled"] ? [rt boolForKey:@"autoWanderEnabled"] : YES;
    self.isFaintedByOverfeed = [rt boolForKey:@"isFaintedByOverfeed"];
}

- (void)saveRuntimeState {
    NSUserDefaults *rt = [[NSUserDefaults alloc] initWithSuiteName:kRuntimeStateSuite];
    [rt setDouble:self.savedXRatio forKey:@"savedXRatio"];
    [rt setDouble:self.savedYRatio forKey:@"savedYRatio"];
    if (self.savedDockSide) [rt setObject:self.savedDockSide forKey:@"savedDockSide"];
    else [rt removeObjectForKey:@"savedDockSide"];
    [rt setDouble:self.hiddenUntil forKey:@"hiddenUntil"];
    [rt setInteger:self.affinityPoints forKey:@"affinityPoints"];
    [rt setInteger:self.hungerLevel forKey:@"hungerLevel"];
    [rt setInteger:self.moodLevel forKey:@"moodLevel"];
    [rt setInteger:self.energyLevel forKey:@"energyLevel"];
    [rt setBool:self.autoWanderEnabled forKey:@"autoWanderEnabled"];
    [rt setBool:self.isFaintedByOverfeed forKey:@"isFaintedByOverfeed"];
    [rt synchronize];
}

- (NSInteger)affinityLevel {
    return 1 + (self.affinityPoints / 25);
}

- (NSString *)moodStatusBadge {
    if (self.moodLevel >= 82) return @"🥰 超开心";
    if (self.moodLevel >= 55) return @"😊 惬意";
    if (self.moodLevel >= 35) return @"🥱 无聊";
    if (self.moodLevel >= 18) return @"🥺 委屈";
    return @"😤 傲娇生气";
}

- (NSString *)artRootPath {
    NSString *jbPath = ROOT_PATH_NS(@"/Library/Application Support/HagemiPet/art");
    if ([[NSFileManager defaultManager] fileExistsAtPath:jbPath]) return jbPath;
    NSString *fallback = @"/Library/Application Support/HagemiPet/art";
    if ([[NSFileManager defaultManager] fileExistsAtPath:fallback]) return fallback;
    return jbPath;
}

- (NSString *)voiceRootPath {
    NSString *jbPath = ROOT_PATH_NS(@"/Library/Application Support/HagemiPet/voice");
    if ([[NSFileManager defaultManager] fileExistsAtPath:jbPath]) return jbPath;
    NSString *fallback = @"/Library/Application Support/HagemiPet/voice";
    if ([[NSFileManager defaultManager] fileExistsAtPath:fallback]) return fallback;
    return jbPath;
}

- (NSString *)resolvedOutfitName {
    if ([self.outfitMode isEqualToString:@"winter"]) return @"winter";
    if ([self.outfitMode isEqualToString:@"default"]) return @"default";
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDate:[NSDate date]];
    BOOL isWinter = (c.month == 12 && c.day >= 20) || (c.month == 1) || (c.month == 2 && c.day <= 20);
    return isWinter ? @"winter" : @"default";
}

@end
