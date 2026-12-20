#import "HagemiVoicePlayer.h"
#import "HagemiPrefs.h"
#import "HagemiLog.h"
#import <AVFoundation/AVFoundation.h>

static HagemiVoicePlayer *gSharedVoicePlayer = nil;

@interface HagemiVoicePlayer () <AVAudioPlayerDelegate>
@property (nonatomic, strong) AVAudioPlayer *player;
@property (nonatomic, assign) NSTimeInterval lastPlayTime;
@property (nonatomic, assign) BOOL sessionConfigured;
@end

@implementation HagemiVoicePlayer

+ (instancetype)sharedPlayer {
    @synchronized(self) {
        if (!gSharedVoicePlayer) {
            gSharedVoicePlayer = [[HagemiVoicePlayer alloc] init];
        }
    }
    return gSharedVoicePlayer;
}

- (void)configureSessionIfNeeded {
    if (self.sessionConfigured) return;
    AVAudioSession *session = [AVAudioSession sharedInstance];
    NSError *err = nil;
    [session setCategory:AVAudioSessionCategoryAmbient
             withOptions:AVAudioSessionCategoryOptionMixWithOthers
                   error:&err];
    if (!err) {
        self.sessionConfigured = YES;
    }
}

- (nullable NSString *)clipNameForKey:(NSString *)key {
    if (key.length == 0) return nil;
    static NSDictionary<NSString *, NSString *> *map = nil;
    if (!map) {
        map = @{
            @"greet_morning":      @"greet_morning",
            @"greet_dawn":         @"greet_morning",
            @"nap_wake":           @"greet_morning",

            @"greet_noon":         @"greet_noon",
            @"eat":                @"greet_noon",
            @"eat_full":           @"greet_noon",
            @"drink":              @"greet_noon",
            @"self_tea_start":     @"greet_noon",
            @"self_tea_done":      @"greet_noon",
            @"hungry":             @"greet_noon",

            @"greet_afternoon":    @"greet_afternoon",
            @"greet_evening":      @"greet_afternoon",
            @"gaming":             @"greet_afternoon",
            @"dance":              @"greet_afternoon",
            @"play_throw":         @"greet_afternoon",
            @"play_catch":         @"greet_afternoon",
            @"level_up":           @"greet_afternoon",
            @"proactive_ecstatic": @"greet_afternoon",
            @"game_win":           @"greet_afternoon",

            @"greet_night":        @"greet_night",
            @"late_night":         @"greet_night",
            @"sleepy_yawn":        @"greet_night",
            @"nap_start":          @"greet_night",

            @"pet":                @"pet",
            @"coax":               @"pet",
            @"digest_done":        @"pet",
            @"starving_saved":     @"pet",

            @"poke":               @"poke",
            @"dock_peek":          @"poke",
            @"talk_offline":       @"poke",
            @"proactive_bored":    @"poke",
            @"idle_ponder":        @"poke",

            @"puffed":             @"puffed",
            @"annoyed":            @"puffed",
            @"redhot":             @"puffed",
            @"touch_cheek":        @"puffed",
            @"touch_weird":        @"puffed",
            @"touch_weird_mad":    @"puffed",
            @"revive_angry":       @"puffed",
            @"nap_disturbed":      @"puffed",
            @"game_lose":          @"puffed",

            @"sulk":               @"sulk",
            @"starving_plea":      @"sulk",
            @"starving_no_energy": @"sulk",
            @"proactive_down":     @"sulk",
            @"overstuffed":        @"sulk",
            @"overstuffed_danger": @"sulk",

            @"grab":               @"grab",
            @"shaken":             @"grab",

            @"touch_feet":         @"touch_feet",

            @"touch_ears":         @"touch_ears",
            @"touch_tail":         @"touch_ears"
        };
    }
    return map[key];
}

- (void)playForKey:(NSString *)key {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (!prefs.enableVoice) return;
    NSString *clip = [self clipNameForKey:key];
    if (clip.length == 0) return;

    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (now - self.lastPlayTime < 0.55) return;

    NSString *dir = [prefs voiceRootPath];
    NSString *path = [dir stringByAppendingPathComponent:[clip stringByAppendingString:@".m4a"]];
    if (![[NSFileManager defaultManager] fileExistsAtPath:path]) {
        path = [dir stringByAppendingPathComponent:[clip stringByAppendingString:@".wav"]];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) return;
    }

    [self configureSessionIfNeeded];
    [self stop];

    NSURL *url = [NSURL fileURLWithPath:path];
    NSError *err = nil;
    AVAudioPlayer *p = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:&err];
    if (err || !p) {
        NSLog(@"[HagemiPet] Voice load failed for %@: %@", path, err);
        return;
    }
    p.delegate = self;
    p.volume = 0.92f;
    [p prepareToPlay];
    if ([p play]) {
        self.player = p;
        self.lastPlayTime = now;
    }
}

- (void)stop {
    if (self.player) {
        if (self.player.isPlaying) {
            [self.player stop];
        }
        self.player.delegate = nil;
        self.player = nil;
    }
}

- (void)audioPlayerDidFinishPlaying:(AVAudioPlayer *)player successfully:(BOOL)flag {
    if (self.player == player) {
        self.player.delegate = nil;
        self.player = nil;
    }
}

@end
