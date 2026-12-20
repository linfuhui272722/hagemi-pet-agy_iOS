#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

extern NSString *const kHagemiPrefsDomain;
extern NSString *const kHagemiPrefsChangedNotification;

@interface HagemiPrefs : NSObject

@property (nonatomic, assign) BOOL enabled;
@property (nonatomic, copy) NSString *outfitMode;       // @"winter", @"default", @"auto"
@property (nonatomic, copy) NSString *language;         // @"zhs", @"en"
@property (nonatomic, assign) CGFloat petHeight;        // 80..240 pt
@property (nonatomic, assign) CGFloat petOpacity;       // 0.3..1.0
@property (nonatomic, assign) BOOL showOnLockScreen;
@property (nonatomic, assign) BOOL enableSpeechBubbles;
@property (nonatomic, assign) BOOL enableVoice;
@property (nonatomic, assign) BOOL enableIdleVignettes;
@property (nonatomic, assign) BOOL enableParticles;

// Optional Gemini Chat API (text-only, silent)
@property (nonatomic, copy) NSString *geminiAPIKey;
@property (nonatomic, copy) NSString *geminiModel;
@property (nonatomic, copy) NSString *geminiBaseURL;

// Runtime state persisted across resprings
@property (nonatomic, assign) CGFloat savedXRatio;
@property (nonatomic, assign) CGFloat savedYRatio;
@property (nonatomic, copy, nullable) NSString *savedDockSide; // @"left", @"right", nil
@property (nonatomic, assign) NSTimeInterval hiddenUntil;

// Pet care, emotion & autonomous behavior state (1.2.0)
@property (nonatomic, assign) NSInteger affinityPoints;
@property (nonatomic, assign) NSInteger hungerLevel;    // 0..120 (>100 = overstuffed)
@property (nonatomic, assign) NSInteger moodLevel;      // 0..100
@property (nonatomic, assign) NSInteger energyLevel;    // 0..100
@property (nonatomic, assign) BOOL autoWanderEnabled;   // Free Random Mode (logical autonomous AI)
@property (nonatomic, assign) BOOL isFaintedByOverfeed; // 1.3.0: >200% hunger stuffed-to-death state

+ (instancetype)sharedPrefs;
- (void)reload;
- (void)saveRuntimeState;
- (void)setValue:(id)value forPrefKey:(NSString *)key;
- (NSString *)artRootPath;
- (NSString *)voiceRootPath;
- (NSString *)resolvedOutfitName; // Returns @"winter" or @"default"
- (NSInteger)affinityLevel;
- (NSString *)moodStatusBadge;

@end
