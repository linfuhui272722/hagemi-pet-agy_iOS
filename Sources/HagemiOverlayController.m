#import "HagemiOverlayController.h"
#import "HagemiPetView.h"
#import "HagemiPrefs.h"
#import "HagemiLines.h"
#import "HagemiVoicePlayer.h"
#import "HagemiChatClient.h"
#import "HagemiRigLoader.h"
#import "HagemiLog.h"

typedef NS_ENUM(NSInteger, HagemiTouchZone) {
    HagemiTouchZoneHead = 0,
    HagemiTouchZoneEars,
    HagemiTouchZoneCheek,
    HagemiTouchZoneWeird,
    HagemiTouchZoneTail,
    HagemiTouchZoneFeet
};

typedef NS_ENUM(NSInteger, HagemiWalkPurpose) {
    HagemiWalkPurposeNone = 0,
    HagemiWalkPurposeToyChase,
    HagemiWalkPurposeDigest,
    HagemiWalkPurposeToCornerNap,
    HagemiWalkPurposeApproachUser,
    HagemiWalkPurposeLeisureGame,
    HagemiWalkPurposeLeisureTea,
    HagemiWalkPurposeStarvingPlea
};

@implementation HagemiOverlayWindow

- (BOOL)_canAffectStatusBarAppearance {
    return NO;
}

- (BOOL)_shouldControlAutorotation {
    return NO;
}

- (BOOL)canBecomeKeyWindow {
    return (self.chatHitView && !self.chatHitView.hidden);
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden || self.alpha < 0.01) return nil;

    if (self.chatHitView && !self.chatHitView.hidden) {
        return [super hitTest:point withEvent:event];
    }
    if (self.menuHitView && !self.menuHitView.hidden) {
        UIView *hit = [super hitTest:point withEvent:event];
        return hit ?: self.rootViewController.view;
    }
    if (self.bubbleHitView && !self.bubbleHitView.hidden && self.bubbleHitView.alpha > 0.05) {
        CGPoint bp = [self convertPoint:point toView:self.bubbleHitView];
        if ([self.bubbleHitView pointInside:bp withEvent:event]) {
            return [super hitTest:point withEvent:event];
        }
    }
    if (self.petHitView && !self.petHitView.hidden) {
        CGPoint pp = [self convertPoint:point toView:self.petHitView];
        if ([self.petHitView pointInside:pp withEvent:event]) {
            return [super hitTest:point withEvent:event];
        }
    }
    return nil;
}

@end

static HagemiOverlayController *gSharedOverlay = nil;

@interface HagemiOverlayController () <UITextFieldDelegate, HagemiChatClientDelegate>

@property (nonatomic, strong) HagemiOverlayWindow *overlayWindow;
@property (nonatomic, strong) HagemiPetView *petView;

@property (nonatomic, strong) UIVisualEffectView *bubbleView;
@property (nonatomic, strong) UILabel *bubbleLabel;
@property (nonatomic, strong) NSTimer *bubbleHideTimer;

@property (nonatomic, strong) UIVisualEffectView *menuView;
@property (nonatomic, strong) UIScrollView *menuScroll;
@property (nonatomic, strong) UIStackView *menuStack;

@property (nonatomic, strong) UIVisualEffectView *chatContainer;
@property (nonatomic, strong) UITextField *chatInput;
@property (nonatomic, strong) UILabel *chatStatusLabel;

// Logical autonomous walking & multi-step behavior chains (1.2.0)
@property (nonatomic, strong, nullable) UILabel *yarnBallView;
@property (nonatomic, assign) CGPoint walkTarget;
@property (nonatomic, assign) BOOL isWalking;
@property (nonatomic, assign) HagemiWalkPurpose walkPurpose;
@property (nonatomic, strong, nullable) CADisplayLink *walkLink;
@property (nonatomic, assign) CFTimeInterval walkLastTime;

@property (nonatomic, strong, nullable) NSTimer *autonomousTimer;
@property (nonatomic, assign) BOOL isNapping;
@property (nonatomic, assign) CFTimeInterval lastInteractionTime;
@property (nonatomic, assign) NSInteger recentDrinkCount;
@property (nonatomic, assign) CFTimeInterval lastDrinkTime;
@property (nonatomic, assign) NSInteger chainToken;

// Pomodoro & Battery care
@property (nonatomic, assign) BOOL pomodoroActive;
@property (nonatomic, assign) NSTimeInterval pomodoroEndTime;
@property (nonatomic, strong, nullable) NSTimer *pomodoroTimer;
@property (nonatomic, assign) UIDeviceBatteryState lastBatteryState;
@property (nonatomic, assign) BOOL lowBatteryWarned;

@property (nonatomic, assign) NSInteger pokeCount;
@property (nonatomic, assign) CFTimeInterval lastPokeTime;
@property (nonatomic, assign) BOOL isSulking;
@property (nonatomic, assign) BOOL isLockScreenActive;
@property (nonatomic, assign) NSInteger installRetries;

@property (nonatomic, assign) BOOL isStrokingZone;
@property (nonatomic, assign) BOOL hasTriggeredStroke;
@property (nonatomic, assign) CFTimeInterval lastZoneTriggerTime;
@property (nonatomic, strong) UIButton *menuBackdrop;
@property (nonatomic, assign) CGPoint strokeStartInView;
@property (nonatomic, assign) NSInteger strokeLastDir;
@property (nonatomic, assign) NSInteger strokeReversals;
@property (nonatomic, assign) HagemiTouchZone activeTouchZone;
@property (nonatomic, assign) CGFloat patAccumX;
@property (nonatomic, assign) NSInteger weirdTouchCount;
@property (nonatomic, assign) CFTimeInterval lastWeirdTouchTime;
@property (nonatomic, assign) NSInteger shakeDirection;
@property (nonatomic, assign) NSInteger shakeReversals;
@property (nonatomic, assign) CFTimeInterval lastShakeTime;
@property (nonatomic, assign) CGPoint throwVelocity;
@property (nonatomic, strong) CADisplayLink *throwLink;

@property (nonatomic, strong) NSTimer *ambientTimer;
@property (nonatomic, assign) BOOL hasGreeted;
@property (nonatomic, assign) CGSize lastViewBoundsSize;

@end

@implementation HagemiOverlayController

+ (instancetype)sharedController {
    @synchronized(self) {
        if (!gSharedOverlay) {
            gSharedOverlay = [[HagemiOverlayController alloc] init];
        }
    }
    return gSharedOverlay;
}

- (UIWindowScene *)findActiveWindowScene {
    NSSet<UIScene *> *scenes = [UIApplication sharedApplication].connectedScenes;
    UIWindowScene *fallback = nil;
    UIScreen *mainScreen = [UIScreen mainScreen];
    for (UIScene *scene in scenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *ws = (UIWindowScene *)scene;
        if (ws.screen == mainScreen && ws.activationState == UISceneActivationStateForegroundActive) {
            return ws;
        }
        if (ws.screen == mainScreen && !fallback) {
            fallback = ws;
        }
    }
    return fallback;
}

- (void)installOnActiveScene {
    if (![NSThread isMainThread]) {
        [self performSelectorOnMainThread:@selector(installOnActiveScene) withObject:nil waitUntilDone:NO];
        return;
    }
    @try {
        if (self.overlayWindow) {
            [self updateVisibility];
            return;
        }

        UIWindowScene *scene = [self findActiveWindowScene];
        HagemiLog(@"installOnActiveScene v1.2.0 try=%ld scene=%@", (long)self.installRetries, scene);
        if (!scene) {
            if (self.installRetries < 8) {
                self.installRetries++;
                [self performSelector:@selector(installOnActiveScene) withObject:nil afterDelay:1.5];
            } else {
                HagemiLog(@"installOnActiveScene gave up: no UIWindowScene found");
            }
            return;
        }

        self.overlayWindow = [[HagemiOverlayWindow alloc] initWithWindowScene:scene];
        self.overlayWindow.frame = scene.coordinateSpace.bounds;
        self.overlayWindow.windowLevel = UIWindowLevelStatusBar + 120.0;
        self.overlayWindow.backgroundColor = [UIColor clearColor];
        self.overlayWindow.opaque = NO;
        self.overlayWindow.rootViewController = self;
        self.overlayWindow.hidden = NO;

        self.lastInteractionTime = CACurrentMediaTime();

        [self setupSubviewsIfNeeded];
        [self restorePosition];
        if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
        } else {
            [self syncBaseStateToEmotion];
        }
        [self updateVisibility];
        [self.petView startAnimating];
        [self setupBatteryMonitoring];
        [self scheduleNextAutonomousDecision];

        HagemiLog(@"installOnActiveScene v1.2.0 SUCCESS frame=%@", NSStringFromCGRect(self.overlayWindow.frame));

        if (!self.hasGreeted) {
            self.hasGreeted = YES;
            [self performSelector:@selector(playGreeting) withObject:nil afterDelay:1.4];
        }

        if (!self.ambientTimer) {
            self.ambientTimer = [NSTimer scheduledTimerWithTimeInterval:60.0 target:self selector:@selector(ambientTick) userInfo:nil repeats:YES];
        }
    } @catch (NSException *ex) {
        HagemiLog(@"installOnActiveScene EXCEPTION: %@ | %@", ex, ex.callStackSymbols);
    }
}

- (void)setupSubviewsIfNeeded {
    if (self.petView) return;
    self.view.backgroundColor = [UIColor clearColor];
    [HagemiChatClient sharedClient].delegate = self;

    UITapGestureRecognizer *bgTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBackgroundTap:)];
    bgTap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:bgTap];

    CGFloat h = [HagemiPrefs sharedPrefs].petHeight;
    CGFloat w = h * (700.0 / 640.0);
    self.petView = [[HagemiPetView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
    self.petView.alpha = [HagemiPrefs sharedPrefs].petOpacity;
    [self.view addSubview:self.petView];

    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handlePetDoubleTap:)];
    doubleTap.numberOfTapsRequired = 2;
    [self.petView addGestureRecognizer:doubleTap];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handlePetTap:)];
    tap.numberOfTapsRequired = 1;
    [tap requireGestureRecognizerToFail:doubleTap];
    [self.petView addGestureRecognizer:tap];

    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePetPan:)];
    [self.petView addGestureRecognizer:pan];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handlePetLongPress:)];
    lp.minimumPressDuration = 0.42;
    [self.petView addGestureRecognizer:lp];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterial];
    self.bubbleView = [[UIVisualEffectView alloc] initWithEffect:blur];
    self.bubbleView.layer.cornerRadius = 14.0;
    self.bubbleView.layer.masksToBounds = YES;
    self.bubbleView.layer.borderWidth = 0.75;
    self.bubbleView.layer.borderColor = [[UIColor colorWithRed:0.62 green:0.52 blue:0.96 alpha:0.45] CGColor];
    self.bubbleView.hidden = YES;
    self.bubbleView.alpha = 0.0;

    self.bubbleLabel = [[UILabel alloc] init];
    self.bubbleLabel.numberOfLines = 0;
    self.bubbleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
    self.bubbleLabel.textColor = [UIColor labelColor];
    self.bubbleLabel.textAlignment = NSTextAlignmentLeft;
    [self.bubbleView.contentView addSubview:self.bubbleLabel];

    UITapGestureRecognizer *bubbleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(hideBubble)];
    [self.bubbleView addGestureRecognizer:bubbleTap];
    [self.view addSubview:self.bubbleView];

    self.menuView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    self.menuView.layer.cornerRadius = 16.0;
    self.menuView.layer.masksToBounds = YES;
    self.menuView.layer.borderWidth = 0.75;
    self.menuView.layer.borderColor = [[UIColor separatorColor] CGColor];
    self.menuView.hidden = YES;

    self.menuScroll = [[UIScrollView alloc] init];
    self.menuScroll.showsVerticalScrollIndicator = YES;
    self.menuScroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.menuView.contentView addSubview:self.menuScroll];

    self.menuStack = [[UIStackView alloc] init];
    self.menuStack.axis = UILayoutConstraintAxisVertical;
    self.menuStack.spacing = 3.0;
    self.menuStack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.menuScroll addSubview:self.menuStack];

    [NSLayoutConstraint activateConstraints:@[
        [self.menuScroll.topAnchor constraintEqualToAnchor:self.menuView.contentView.topAnchor constant:8],
        [self.menuScroll.bottomAnchor constraintEqualToAnchor:self.menuView.contentView.bottomAnchor constant:-8],
        [self.menuScroll.leadingAnchor constraintEqualToAnchor:self.menuView.contentView.leadingAnchor constant:8],
        [self.menuScroll.trailingAnchor constraintEqualToAnchor:self.menuView.contentView.trailingAnchor constant:-8],

        [self.menuStack.topAnchor constraintEqualToAnchor:self.menuScroll.contentLayoutGuide.topAnchor],
        [self.menuStack.bottomAnchor constraintEqualToAnchor:self.menuScroll.contentLayoutGuide.bottomAnchor],
        [self.menuStack.leadingAnchor constraintEqualToAnchor:self.menuScroll.contentLayoutGuide.leadingAnchor],
        [self.menuStack.trailingAnchor constraintEqualToAnchor:self.menuScroll.contentLayoutGuide.trailingAnchor],
        [self.menuStack.widthAnchor constraintEqualToAnchor:self.menuScroll.frameLayoutGuide.widthAnchor],
    ]];
        self.menuBackdrop = [UIButton buttonWithType:UIButtonTypeCustom];
    self.menuBackdrop.frame = self.view.bounds;
    self.menuBackdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.menuBackdrop.backgroundColor = [UIColor clearColor];
    self.menuBackdrop.hidden = YES;
    [self.menuBackdrop addTarget:self action:@selector(handleBackdropTap) forControlEvents:UIControlEventTouchDown];
    [self.view addSubview:self.menuBackdrop];
    [self.view addSubview:self.menuView];

    [self setupChatContainer];

    self.overlayWindow.petHitView = self.petView;
    self.overlayWindow.bubbleHitView = self.bubbleView;
    self.overlayWindow.menuHitView = self.menuView;
    self.overlayWindow.chatHitView = self.chatContainer;
}

- (void)setupChatContainer {
    self.chatContainer = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterial]];
    self.chatContainer.layer.cornerRadius = 18.0;
    self.chatContainer.layer.masksToBounds = YES;
    self.chatContainer.layer.borderWidth = 0.75;
    self.chatContainer.layer.borderColor = [[UIColor separatorColor] CGColor];
    self.chatContainer.hidden = YES;

    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, 220, 22)];
    title.text = @"💬 和哈基米聊天";
    title.font = [UIFont boldSystemFontOfSize:15.0];
    title.textColor = [UIColor labelColor];
    [self.chatContainer.contentView addSubview:title];

    UIButton *closeBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    closeBtn.frame = CGRectMake(258, 8, 30, 30);
    [closeBtn setTitle:@"✕" forState:UIControlStateNormal];
    closeBtn.titleLabel.font = [UIFont boldSystemFontOfSize:15.0];
    [closeBtn addTarget:self action:@selector(closeChat) forControlEvents:UIControlEventTouchUpInside];
    [self.chatContainer.contentView addSubview:closeBtn];

    self.chatStatusLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 36, 268, 18)];
    self.chatStatusLabel.font = [UIFont systemFontOfSize:11.5];
    self.chatStatusLabel.textColor = [UIColor secondaryLabelColor];
    self.chatStatusLabel.text = @"静音文字模式 · 记忆最近 20 条对话";
    [self.chatContainer.contentView addSubview:self.chatStatusLabel];

    self.chatInput = [[UITextField alloc] initWithFrame:CGRectMake(16, 62, 198, 36)];
    self.chatInput.borderStyle = UITextBorderStyleRoundedRect;
    self.chatInput.placeholder = @"对哈基米说点什么…";
    self.chatInput.font = [UIFont systemFontOfSize:14.0];
    self.chatInput.returnKeyType = UIReturnKeySend;
    self.chatInput.delegate = self;
    [self.chatContainer.contentView addSubview:self.chatInput];

    UIButton *sendBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    sendBtn.frame = CGRectMake(220, 62, 64, 36);
    sendBtn.backgroundColor = [UIColor colorWithRed:0.46 green:0.38 blue:0.92 alpha:1.0];
    [sendBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [sendBtn setTitle:@"发送" forState:UIControlStateNormal];
    sendBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14.0];
    sendBtn.layer.cornerRadius = 8.0;
    [sendBtn addTarget:self action:@selector(sendChatMessage) forControlEvents:UIControlEventTouchUpInside];
    [self.chatContainer.contentView addSubview:sendBtn];

    [self.view addSubview:self.chatContainer];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.menuBackdrop) self.menuBackdrop.frame = self.view.bounds;
    CGSize sz = self.view.bounds.size;
    if (!CGSizeEqualToSize(sz, self.lastViewBoundsSize) && sz.width > 1 && sz.height > 1) {
        self.lastViewBoundsSize = sz;
        [self clampPetToBounds];
        [self layoutBubble];
    }
}

#pragma mark - Emotion, Care & State Sync (1.2.0)

- (void)noteUserInteraction {
    self.lastInteractionTime = CACurrentMediaTime();
    self.chainToken++;
}

- (void)adjustMood:(NSInteger)moodDelta energy:(NSInteger)energyDelta affinity:(NSInteger)affinityDelta {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSInteger oldLv = [prefs affinityLevel];

    prefs.moodLevel = MAX(0, MIN(100, prefs.moodLevel + moodDelta));
    prefs.energyLevel = MAX(0, MIN(100, prefs.energyLevel + energyDelta));
    prefs.affinityPoints = MAX(0, prefs.affinityPoints + affinityDelta);
    [prefs saveRuntimeState];

    [self syncBaseStateToEmotion];

    NSInteger newLv = [prefs affinityLevel];
    if (affinityDelta > 0 && newLv > oldLv) {
        [self.petView overrideState:@"dancing" duration:4.5];
        [self.petView playGesture:@"spin"];
        [self.petView burstFX:HagemiFXTypeHearts count:6];
        [self.petView burstFX:HagemiFXTypeStars count:5];
        NSString *line = [HagemiLines randomLineForKey:@"level_up" language:prefs.language];
        [self say:[NSString stringWithFormat:@"Lv.%ld! %@", (long)newLv, line] duration:4.5];
    }
}

- (void)syncBaseStateToEmotion {
    if (self.petView.isDocked) return;
    if (self.pomodoroActive) {
        [self.petView setBaseState:@"writing"];
        return;
    }
    if (self.isNapping) {
        [self.petView setBaseState:@"sleeping"];
        return;
    }
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (self.isSulking || prefs.moodLevel < 15) {
        [self.petView setBaseState:@"sulk"];
    } else if (prefs.hungerLevel <= 15 || prefs.energyLevel <= 15 || prefs.moodLevel < 30) {
        [self.petView setBaseState:@"tired"];
    } else {
        [self.petView setBaseState:@"idle"];
    }
}

#pragma mark - Battery Care

- (void)setupBatteryMonitoring {
    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;
    self.lastBatteryState = dev.batteryState;
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleBatteryStateChanged:)
                                                 name:UIDeviceBatteryStateDidChangeNotification
                                               object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(handleBatteryLevelChanged:)
                                                 name:UIDeviceBatteryLevelDidChangeNotification
                                               object:nil];
}

- (void)handleBatteryStateChanged:(NSNotification *)note {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    UIDeviceBatteryState st = [UIDevice currentDevice].batteryState;
    if (st == UIDeviceBatteryStateCharging && self.lastBatteryState != UIDeviceBatteryStateCharging) {
        self.lowBatteryWarned = NO;
        if (!self.overlayWindow.hidden && !self.petView.isDocked) {
            [self adjustMood:5 energy:10 affinity:0];
            [self.petView overrideState:@"happy" duration:3.6];
            [self.petView playGesture:@"hop"];
            [self.petView burstFX:HagemiFXTypeSparkles count:5];
            [self say:[HagemiLines randomLineForKey:@"battery_charging" language:[HagemiPrefs sharedPrefs].language] duration:3.6];
        }
    }
    self.lastBatteryState = st;
}

- (void)handleBatteryLevelChanged:(NSNotification *)note {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    UIDevice *dev = [UIDevice currentDevice];
    if (dev.batteryState == UIDeviceBatteryStateUnplugged && dev.batteryLevel > 0 && dev.batteryLevel <= 0.20f && !self.lowBatteryWarned) {
        self.lowBatteryWarned = YES;
        if (!self.overlayWindow.hidden && !self.petView.isDocked) {
            [self.petView overrideState:@"tired" duration:4.0];
            [self say:[HagemiLines randomLineForKey:@"battery_low" language:[HagemiPrefs sharedPrefs].language] duration:4.2];
        }
    }
}

#pragma mark - Visibility & Prefs

- (void)reloadPreferences {
    if (![NSThread isMainThread]) {
        [self performSelectorOnMainThread:@selector(reloadPreferences) withObject:nil waitUntilDone:NO];
        return;
    }
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    [prefs reload];
    HagemiLog(@"reloadPreferences enabled=%d outfit=%@ height=%.0f", prefs.enabled, prefs.outfitMode, prefs.petHeight);
    if (!self.petView) return;

    CGFloat h = prefs.petHeight;
    CGFloat w = h * (700.0 / 640.0);
    CGPoint center = self.petView.center;
    self.petView.bounds = CGRectMake(0, 0, w, h);
    self.petView.center = center;
    [self.petView refreshOutfitAndSize];
    [self clampPetToBounds];
    [self updateVisibility];
}

- (void)applyLockStateNumber:(NSNumber *)num {
    self.isLockScreenActive = [num boolValue];
    [self updateVisibility];
}

- (void)setLockScreenActive:(BOOL)locked {
    [self performSelectorOnMainThread:@selector(applyLockStateNumber:) withObject:@(locked) waitUntilDone:NO];
}

- (void)updateVisibility {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    BOOL snoozed = (prefs.hiddenUntil > [[NSDate date] timeIntervalSince1970]);
    BOOL hideForLock = self.isLockScreenActive && !prefs.showOnLockScreen;
    BOOL shouldShow = prefs.enabled && !snoozed && !hideForLock;

    self.overlayWindow.hidden = !shouldShow;
    if (shouldShow) {
        [self.petView startAnimating];
    } else {
        [self stopWalking];
        [self.petView stopAnimating];
    }
}

#pragma mark - Positioning & Edge Docking

- (void)restorePosition {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    CGSize screen = self.view.bounds.size;
    CGFloat x = screen.width * prefs.savedXRatio;
    CGFloat y = screen.height * prefs.savedYRatio;
    self.petView.center = CGPointMake(x, y);

    if ([prefs.savedDockSide isEqualToString:@"left"] || [prefs.savedDockSide isEqualToString:@"right"]) {
        [self dockToSide:prefs.savedDockSide];
    } else {
        [self clampPetToBounds];
    }
}

- (void)persistPosition {
    CGSize screen = self.view.bounds.size;
    if (screen.width <= 1 || screen.height <= 1) return;
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    prefs.savedXRatio = self.petView.center.x / screen.width;
    prefs.savedYRatio = self.petView.center.y / screen.height;
    prefs.savedDockSide = self.petView.isDocked ? self.petView.dockSide : nil;
    [prefs saveRuntimeState];
}

- (void)clampPetToBounds {
    CGSize screen = self.view.bounds.size;
    if (screen.width <= 1 || screen.height <= 1) return;
    CGFloat halfW = self.petView.bounds.size.width * 0.42;
    CGFloat halfH = self.petView.bounds.size.height * 0.48;
    CGFloat topSafe = 44.0 + halfH;
    CGFloat botSafe = screen.height - 24.0 - halfH;

    CGPoint c = self.petView.center;
    if (self.petView.isDocked) {
        c.x = [self.petView.dockSide isEqualToString:@"left"]
            ? (self.petView.bounds.size.width * 0.28)
            : (screen.width - self.petView.bounds.size.width * 0.28);
    } else {
        c.x = MAX(halfW, MIN(screen.width - halfW, c.x));
    }
    c.y = MAX(topSafe, MIN(MAX(topSafe, botSafe), c.y));
    self.petView.center = c;
    [self layoutBubble];
}

- (void)dockToSide:(NSString *)side {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self stopWalking];
    self.isNapping = NO;
    self.petView.facingLeft = NO;
    self.petView.isDocked = YES;
    self.petView.dockSide = side;
    NSString *state = [side isEqualToString:@"left"] ? @"dockLeft" : @"dockRight";
    [self.petView setBaseState:state];
    [self clampPetToBounds];
    [self persistPosition];
}

- (void)undock {
    if (!self.petView.isDocked) return;
    self.petView.isDocked = NO;
    self.petView.dockSide = nil;
    [self syncBaseStateToEmotion];
    [self persistPosition];
}

#pragma mark - Logical Free Random Mode Engine (1.2.0)

- (void)scheduleNextAutonomousDecision {
    [self.autonomousTimer invalidate];
    NSTimeInterval delay = 95.0 + (NSTimeInterval)arc4random_uniform(66);
    self.autonomousTimer = [NSTimer scheduledTimerWithTimeInterval:delay target:self selector:@selector(evaluateAutonomousBehavior) userInfo:nil repeats:NO];
}

- (CGPoint)randomPointInSafeBoundsWithPadding:(CGFloat)pad {
    CGSize screen = self.view.bounds.size;
    CGFloat halfW = self.petView.bounds.size.width * 0.45 + pad;
    CGFloat halfH = self.petView.bounds.size.height * 0.50 + pad;
    CGFloat minX = MIN(screen.width * 0.4, halfW);
    CGFloat maxX = MAX(minX + 10.0, screen.width - halfW);
    CGFloat minY = MIN(screen.height * 0.4, 72.0 + halfH);
    CGFloat maxY = MAX(minY + 10.0, screen.height - 44.0 - halfH);

    CGFloat tx = minX + ((CGFloat)arc4random_uniform(1000) / 1000.0) * (maxX - minX);
    CGFloat ty = minY + ((CGFloat)arc4random_uniform(1000) / 1000.0) * (maxY - minY);
    return CGPointMake(tx, ty);
}

- (void)evaluateAutonomousBehavior {
    [self scheduleNextAutonomousDecision];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (prefs.isFaintedByOverfeed || !prefs.autoWanderEnabled || self.overlayWindow.hidden || self.petView.isDocked || self.pomodoroActive || self.isWalking || self.isNapping || !self.menuView.hidden || !self.chatContainer.hidden) {
        return;
    }
    CGSize screen = self.view.bounds.size;
    if (screen.width < 120 || screen.height < 120) return;

    NSString *lang = prefs.language;
    CFTimeInterval idleSinceUser = CACurrentMediaTime() - self.lastInteractionTime;
    NSInteger hour = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];

    // Priority 1: Overstuffed (>100 hunger) -> logical digestion walk chain!
    if (prefs.hungerLevel > 100) {
        [self say:[HagemiLines randomLineForKey:@"digest_walk" language:lang] duration:3.6];
        [self walkToPoint:[self randomPointInSafeBoundsWithPadding:16.0] purpose:HagemiWalkPurposeDigest];
        return;
    }

    // Priority 2: Starving (<=15 hunger) -> proactively drift toward lower-center to plead for food!
    if (prefs.hungerLevel <= 15) {
        CGPoint pleadPt = CGPointMake(screen.width * (0.35 + (arc4random_uniform(30) / 100.0)),
                                      screen.height * 0.72);
        [self walkToPoint:pleadPt purpose:HagemiWalkPurposeStarvingPlea];
        return;
    }

    // Priority 3: Low energy (<=22) or late night (0..4) -> yawn -> walk to cozy corner -> catnap -> stretch wake!
    if (prefs.energyLevel <= 22 || (hour >= 0 && hour < 5 && arc4random_uniform(3) == 0)) {
        self.chainToken++;
        NSNumber *tok = @(self.chainToken);
        [self.petView overrideState:@"yawn" duration:3.0];
        [self say:[HagemiLines randomLineForKey:@"sleepy_yawn" language:lang] duration:3.2];
        [self performSelector:@selector(chainStepWalkToNapCorner:) withObject:tok afterDelay:2.8];
        return;
    }

    // Priority 4: Sulking or very low mood -> sulky pout or proactive gentle plea for comfort
    if (self.isSulking || prefs.moodLevel < 25) {
        if (arc4random_uniform(2) == 0) {
            [self.petView overrideState:@"tired" duration:4.0];
            [self say:[HagemiLines randomLineForKey:(self.isSulking ? @"sulk" : @"proactive_down") language:lang] duration:4.0];
        }
        return;
    }

    // Priority 5: Proactive attention-seeking when user hasn't interacted for > 75s
    if (idleSinceUser > 180.0 && arc4random_uniform(4) == 0) {
        CGPoint midPt = CGPointMake(screen.width * (0.32 + (arc4random_uniform(36) / 100.0)),
                                    screen.height * (0.42 + (arc4random_uniform(26) / 100.0)));
        [self walkToPoint:midPt purpose:HagemiWalkPurposeApproachUser];
        return;
    }

    // Priority 6: Unhurried, cozy mood-driven activities (55% peaceful rest so she never feels frantic)
    uint32_t roll = arc4random_uniform(100);
    if (roll < 55) {
        // Stay calm and cozy in place without interrupting the user
        return;
    } else if (prefs.moodLevel >= 82 && roll < 68) {
        [self.petView overrideState:@"dancing" duration:5.0];
        [self.petView playGesture:@"spin"];
        [self.petView burstFX:HagemiFXTypeNotes count:3];
        [self say:[HagemiLines randomLineForKey:@"proactive_ecstatic" language:lang] duration:4.0];
        [self adjustMood:0 energy:-4 affinity:0];
    } else if (roll < 80) {
        // Play handheld IN PLACE -> win/lose reaction
        [self handleWalkArrivedWithPurpose:HagemiWalkPurposeLeisureGame];
    } else if (roll < 91) {
        // Sip boba tea IN PLACE -> refresh mood
        [self handleWalkArrivedWithPurpose:HagemiWalkPurposeLeisureTea];
    } else if (roll < 96) {
        // Rare gentle stroll
        HagemiWalkPurpose p = (arc4random_uniform(2) == 0) ? HagemiWalkPurposeLeisureGame : HagemiWalkPurposeLeisureTea;
        [self walkToPoint:[self randomPointInSafeBoundsWithPadding:24.0] purpose:p];
    } else {
        // Gentle idle stretch / ponder in place
        [self.petView overrideState:@"stretch" duration:3.8];
        [self say:[HagemiLines randomLineForKey:@"idle_ponder" language:lang] duration:4.2];
    }
}

- (void)chainStepWalkToNapCorner:(NSNumber *)tok {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if ([tok integerValue] != self.chainToken || self.overlayWindow.hidden || self.petView.isDocked) return;
    CGSize screen = self.view.bounds.size;
    CGFloat halfW = self.petView.bounds.size.width * 0.48;
    CGFloat halfH = self.petView.bounds.size.height * 0.52;
    BOOL leftCorner = (self.petView.center.x < screen.width * 0.5);
    CGPoint corner = CGPointMake(leftCorner ? (halfW + 14.0) : (screen.width - halfW - 14.0),
                                 screen.height - halfH - 36.0);
    [self walkToPoint:corner purpose:HagemiWalkPurposeToCornerNap];
}

- (void)chainStepWakeFromNap:(NSNumber *)tok {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if ([tok integerValue] != self.chainToken || !self.isNapping) return;
    self.isNapping = NO;
    [self adjustMood:10 energy:32 affinity:0];
    [self.petView overrideState:@"stretch" duration:3.8];
    [self.petView playGesture:@"hop"];
    [self.petView burstFX:HagemiFXTypeSparkles count:4];
    [self say:[HagemiLines randomLineForKey:@"nap_wake" language:[HagemiPrefs sharedPrefs].language] duration:4.0];
}

- (void)chainStepFinishGame:(NSNumber *)tok {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if ([tok integerValue] != self.chainToken || self.overlayWindow.hidden || self.petView.isDocked) return;
    NSString *lang = [HagemiPrefs sharedPrefs].language;
    BOOL won = (arc4random_uniform(100) < 62);
    if (won) {
        [self adjustMood:8 energy:-5 affinity:0];
        [self.petView overrideState:@"proud" duration:3.8];
        [self.petView playGesture:@"hop"];
        [self.petView burstFX:HagemiFXTypeStars count:5];
        [self say:[HagemiLines randomLineForKey:@"game_win" language:lang] duration:3.8];
    } else {
        [self adjustMood:-6 energy:-5 affinity:0];
        [self.petView overrideState:@"puffed" duration:3.6];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:2];
        [self say:[HagemiLines randomLineForKey:@"game_lose" language:lang] duration:3.8];
    }
}

- (void)chainStepFinishTea:(NSNumber *)tok {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if ([tok integerValue] != self.chainToken || self.overlayWindow.hidden || self.petView.isDocked) return;
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    prefs.hungerLevel = MIN(100, prefs.hungerLevel + 8);
    [prefs saveRuntimeState];
    [self adjustMood:6 energy:6 affinity:0];
    [self.petView overrideState:@"hum" duration:3.5];
    [self.petView burstFX:HagemiFXTypeNotes count:3];
    [self say:[HagemiLines randomLineForKey:@"self_tea_done" language:prefs.language] duration:3.5];
}

- (void)walkToPoint:(CGPoint)target purpose:(HagemiWalkPurpose)purpose {
    [self stopThrowPhysics];
    [self stopWalking];
    self.walkTarget = target;
    self.isWalking = YES;
    self.walkPurpose = purpose;
    self.petView.facingLeft = (target.x < self.petView.center.x);
    [self.petView overrideState:(purpose == HagemiWalkPurposeStarvingPlea ? @"tired" : @"running") duration:18.0];

    self.walkLastTime = CACurrentMediaTime();
    self.walkLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(stepWalk:)];
    self.walkLink.preferredFramesPerSecond = 30;
    [self.walkLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)stopWalking {
    [self.walkLink invalidate];
    self.walkLink = nil;
    self.isWalking = NO;
    self.walkPurpose = HagemiWalkPurposeNone;
    if (self.yarnBallView) {
        [self.yarnBallView removeFromSuperview];
        self.yarnBallView = nil;
    }
}

- (void)stepWalk:(CADisplayLink *)link {
    CFTimeInterval now = link.timestamp;
    CGFloat dt = (CGFloat)MIN(0.05, MAX(0.001, now - self.walkLastTime));
    self.walkLastTime = now;

    CGPoint c = self.petView.center;
    CGFloat dx = self.walkTarget.x - c.x;
    CGFloat dy = self.walkTarget.y - c.y;
    CGFloat dist = hypot(dx, dy);

    CGFloat speed = 105.0;
    if (self.walkPurpose == HagemiWalkPurposeToyChase) speed = 245.0;
    else if (self.walkPurpose == HagemiWalkPurposeDigest || self.walkPurpose == HagemiWalkPurposeStarvingPlea || self.walkPurpose == HagemiWalkPurposeToCornerNap) speed = 68.0;

    if (dist <= 14.0) {
        HagemiWalkPurpose donePurpose = self.walkPurpose;
        [self stopWalking];
        self.petView.facingLeft = NO;
        [self clampPetToBounds];
        [self persistPosition];
        [self handleWalkArrivedWithPurpose:donePurpose];
        return;
    }

    CGFloat step = MIN(dist, speed * dt);
    c.x += (dx / dist) * step;
    c.y += (dy / dist) * step;
    self.petView.center = c;
    self.petView.facingLeft = (dx < 0);
    self.petView.dragVelocityX = (dx / dist) * speed * 0.5;
    [self layoutBubble];
}

- (void)handleWalkArrivedWithPurpose:(HagemiWalkPurpose)purpose {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *lang = prefs.language;

    if (purpose == HagemiWalkPurposeToyChase) {
        if (prefs.hungerLevel > 100) {
            prefs.hungerLevel = MAX(92, prefs.hungerLevel - 16);
            [prefs saveRuntimeState];
        }
        [self.petView overrideState:@"playing" duration:4.8];
        [self.petView playGesture:@"bounce"];
        [self.petView burstFX:HagemiFXTypeHearts count:5];
        [self.petView burstFX:HagemiFXTypeSparkles count:4];
        [self say:[HagemiLines randomLineForKey:@"play_catch" language:lang] duration:3.8];
        [self adjustMood:10 energy:-8 affinity:4];
        return;
    }

    if (purpose == HagemiWalkPurposeDigest) {
        prefs.hungerLevel = MAX(88, prefs.hungerLevel - 20);
        [prefs saveRuntimeState];
        [self.petView overrideState:@"stretch" duration:3.5];
        [self.petView burstFX:HagemiFXTypeSparkles count:3];
        [self say:[HagemiLines randomLineForKey:@"digest_done" language:lang] duration:3.6];
        [self adjustMood:4 energy:-3 affinity:0];
        return;
    }

    if (purpose == HagemiWalkPurposeStarvingPlea) {
        [self.petView overrideState:@"tired" duration:5.0];
        [self.petView playGesture:@"shiver"];
        [self say:[HagemiLines randomLineForKey:@"starving_plea" language:lang] duration:4.8];
        return;
    }

    if (purpose == HagemiWalkPurposeToCornerNap) {
        self.isNapping = YES;
        self.chainToken++;
        NSNumber *tok = @(self.chainToken);
        [self.petView setBaseState:@"sleeping"];
        [self.petView overrideState:@"sleeping" duration:22.0];
        [self.petView burstFX:HagemiFXTypeSleepZ count:4];
        [self say:[HagemiLines randomLineForKey:@"nap_start" language:lang] duration:3.5];
        [self performSelector:@selector(chainStepWakeFromNap:) withObject:tok afterDelay:18.0];
        return;
    }

    if (purpose == HagemiWalkPurposeApproachUser) {
        [self.petView overrideState:@"asking" duration:4.2];
        [self.petView playGesture:@"hop"];
        NSString *key = (prefs.moodLevel >= 80) ? @"proactive_ecstatic" : @"proactive_bored";
        [self say:[HagemiLines randomLineForKey:key language:lang] duration:4.5];
        return;
    }

    if (purpose == HagemiWalkPurposeLeisureGame) {
        self.chainToken++;
        NSNumber *tok = @(self.chainToken);
        [self.petView overrideState:@"gaming" duration:6.2];
        [self.petView burstFX:HagemiFXTypeSparkles count:3];
        [self say:[HagemiLines randomLineForKey:@"gaming" language:lang] duration:3.5];
        [self performSelector:@selector(chainStepFinishGame:) withObject:tok afterDelay:5.8];
        return;
    }

    if (purpose == HagemiWalkPurposeLeisureTea) {
        self.chainToken++;
        NSNumber *tok = @(self.chainToken);
        [self.petView overrideState:@"drinking" duration:5.4];
        [self.petView burstFX:HagemiFXTypeHearts count:3];
        [self say:[HagemiLines randomLineForKey:@"self_tea_start" language:lang] duration:3.6];
        [self performSelector:@selector(chainStepFinishTea:) withObject:tok afterDelay:5.2];
        return;
    }

    [self syncBaseStateToEmotion];
}

#pragma mark - Speech Bubble (Silent Text Only)

- (void)say:(NSString *)text duration:(NSTimeInterval)duration {
    NSString *voiceKey = [HagemiLines consumeLastKey];
    if (voiceKey.length > 0 && [HagemiPrefs sharedPrefs].enableVoice) {
        [[HagemiVoicePlayer sharedPlayer] playForKey:voiceKey];
    }
    if (![HagemiPrefs sharedPrefs].enableSpeechBubbles || text.length == 0) return;

    [self.bubbleHideTimer invalidate];
    self.bubbleLabel.text = text;

    CGFloat maxW = MIN(264.0, self.view.bounds.size.width - 36.0);
    CGSize textSz = [self.bubbleLabel sizeThatFits:CGSizeMake(maxW - 24.0, 220.0)];
    CGFloat bw = ceil(textSz.width) + 24.0;
    CGFloat bh = ceil(textSz.height) + 16.0;
    self.bubbleView.bounds = CGRectMake(0, 0, bw, bh);
    self.bubbleLabel.frame = CGRectMake(12.0, 8.0, bw - 24.0, bh - 16.0);
    self.bubbleView.hidden = NO;
    self.bubbleView.alpha = 1.0;
    [self layoutBubble];

    self.bubbleHideTimer = [NSTimer scheduledTimerWithTimeInterval:duration target:self selector:@selector(hideBubble) userInfo:nil repeats:NO];
}

- (void)layoutBubble {
    if (self.bubbleView.hidden) return;
    CGSize screen = self.view.bounds.size;
    CGFloat bw = self.bubbleView.bounds.size.width;
    CGFloat bh = self.bubbleView.bounds.size.height;

    CGFloat cx = self.petView.center.x;
    if (self.petView.isDocked) {
        cx = [self.petView.dockSide isEqualToString:@"left"]
            ? (CGRectGetMaxX(self.petView.frame) + bw * 0.4)
            : (CGRectGetMinX(self.petView.frame) - bw * 0.4);
    }
    cx = MAX(bw * 0.5 + 12.0, MIN(screen.width - bw * 0.5 - 12.0, cx));

    CGFloat cy = CGRectGetMinY(self.petView.frame) - bh * 0.5 - 8.0;
    if (cy - bh * 0.5 < 44.0) {
        cy = CGRectGetMaxY(self.petView.frame) + bh * 0.5 + 8.0;
    }
    self.bubbleView.frame = CGRectMake(round(cx - bw * 0.5), round(cy - bh * 0.5), bw, bh);
}

- (void)hideBubble {
    [self.bubbleHideTimer invalidate];
    self.bubbleHideTimer = nil;
    self.bubbleView.alpha = 0.0;
    self.bubbleView.hidden = YES;
}

#pragma mark - Touch & Gesture Interactions

- (void)handleBackgroundTap:(UITapGestureRecognizer *)gr {
    if (!self.menuView.hidden) {
        CGPoint p = [gr locationInView:self.menuView];
        if (![self.menuView pointInside:p withEvent:nil]) [self closeMenu];
    }
    if (!self.chatContainer.hidden) {
        CGPoint p = [gr locationInView:self.chatContainer];
        if (![self.chatContainer pointInside:p withEvent:nil]) [self closeChat];
    }
}

- (void)handlePetDoubleTap:(UITapGestureRecognizer *)gr {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
        [self closeMenu];
        CFTimeInterval nowF = CACurrentMediaTime();
        if (nowF - self.lastZoneTriggerTime >= 2.5) {
            self.lastZoneTriggerTime = nowF;
            [self say:[HagemiLines randomLineForKey:@"fainted_tap" language:[HagemiPrefs sharedPrefs].language] duration:3.8];
        }
        return;
    }
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) {
        [self menuActionToggleDock];
        return;
    }
    if (self.isNapping) {
        self.isNapping = NO;
        if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
        } else {
            [self syncBaseStateToEmotion];
        }
        [self.petView overrideState:@"puffed" duration:3.4];
        [self.petView playGesture:@"shiver"];
        [self say:[HagemiLines randomLineForKey:@"nap_disturbed" language:[HagemiPrefs sharedPrefs].language] duration:3.6];
        [self adjustMood:-6 energy:0 affinity:0];
        return;
    }
    if (self.isSulking) {
        [self triggerHeadPat];
        return;
    }
    [self stopWalking];
    [self menuActionDance];
}

- (void)handlePetTap:(UITapGestureRecognizer *)gr {
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *lang = prefs.language;

    if (prefs.isFaintedByOverfeed) {
        CFTimeInterval nowF = CACurrentMediaTime();
        if (nowF - self.lastZoneTriggerTime >= 2.5) {
            self.lastZoneTriggerTime = nowF;
            [self say:[HagemiLines randomLineForKey:@"fainted_tap" language:lang] duration:3.8];
        }
        return;
    }

    if (self.petView.isDocked) {
        NSString *peek = [self.petView.dockSide isEqualToString:@"left"] ? @"dockLeftPeek" : @"dockRightPeek";
        [self.petView overrideState:peek duration:3.2];
        [self say:[HagemiLines randomLineForKey:@"dock_peek" language:lang] duration:3.2];
        return;
    }

    if (self.isNapping) {
        self.isNapping = NO;
        if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
        } else {
            [self syncBaseStateToEmotion];
        }
        [self.petView overrideState:@"surprised" duration:3.0];
        [self.petView playGesture:@"hop"];
        [self say:[HagemiLines randomLineForKey:@"nap_disturbed" language:lang] duration:3.5];
        [self adjustMood:-5 energy:0 affinity:0];
        return;
    }

    if (self.pomodoroActive) {
        NSInteger remainSec = (NSInteger)MAX(0, self.pomodoroEndTime - [[NSDate date] timeIntervalSince1970]);
        NSInteger mins = remainSec / 60;
        NSInteger secs = remainSec % 60;
        [self.petView playGesture:@"hop"];
        [self say:[NSString stringWithFormat:@"🍅 专注陪学中 · 剩余 %02ld:%02ld，继续加油喵！", (long)mins, (long)secs] duration:3.0];
        return;
    }

    if (prefs.hungerLevel <= 15) {
        [self.petView overrideState:@"tired" duration:3.5];
        [self.petView playGesture:@"shiver"];
        [self say:[HagemiLines randomLineForKey:@"starving_plea" language:lang] duration:4.0];
        return;
    }

    if (self.isSulking) {
        [self.petView playGesture:@"shiver"];
        [self say:[HagemiLines randomLineForKey:@"sulk" language:lang] duration:3.0];
        return;
    }

    CGPoint tapLoc = [gr locationInView:self.petView];
    HagemiTouchZone tapZone = [self touchZoneForPoint:tapLoc];
    if (tapZone == HagemiTouchZoneTail || tapZone == HagemiTouchZoneWeird || tapZone == HagemiTouchZoneFeet) {
        [self triggerTouchZone:tapZone];
        return;
    }

    CFTimeInterval now = CACurrentMediaTime();
    if (now - self.lastPokeTime > 18.0) self.pokeCount = 0;
    self.lastPokeTime = now;
    self.pokeCount++;

    if (self.pokeCount <= 2) {
        [self.petView overrideState:@"surprised" duration:2.2];
        [self.petView playGesture:@"hop"];
        [self say:[HagemiLines randomLineForKey:@"poke" language:lang] duration:2.4];
    } else if (self.pokeCount <= 4) {
        [self adjustMood:-4 energy:0 affinity:0];
        [self.petView overrideState:@"annoyed" duration:2.8];
        [self.petView playGesture:@"squish"];
        [self say:[HagemiLines randomLineForKey:@"annoyed" language:lang] duration:2.8];
    } else if (self.pokeCount <= 6) {
        [self adjustMood:-8 energy:0 affinity:0];
        [self.petView overrideState:@"puffed" duration:3.2];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:2];
        [self say:[HagemiLines randomLineForKey:@"puffed" language:lang] duration:3.2];
    } else if (self.pokeCount == 7) {
        [self adjustMood:-12 energy:0 affinity:0];
        [self.petView overrideState:@"redhot" duration:3.0];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:4];
        [self say:[HagemiLines randomLineForKey:@"redhot" language:lang] duration:3.0];
    } else {
        [self stopWalking];
        self.isSulking = YES;
        [self adjustMood:-15 energy:0 affinity:0];
        [self.petView setBaseState:@"sulk"];
        [self say:[HagemiLines randomLineForKey:@"sulk" language:lang] duration:4.0];
    }
}

- (void)showForgivenAfterCoax {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self.petView overrideState:@"forgiven" duration:2.4];
}

- (HagemiTouchZone)touchZoneForPoint:(CGPoint)pt {
    CGFloat w = MAX(1.0, self.petView.bounds.size.width);
    CGFloat h = MAX(1.0, self.petView.bounds.size.height);
    CGFloat rx = pt.x / w;
    CGFloat ry = pt.y / h;
    if (self.petView.facingLeft) {
        rx = 1.0 - rx;
    }

    if (ry <= 0.22 && (rx < 0.36 || rx > 0.64)) {
        return HagemiTouchZoneEars;
    }
    if (ry <= 0.36) {
        return HagemiTouchZoneHead;
    }
    if (ry <= 0.50) {
        return HagemiTouchZoneCheek;
    }
    if (ry > 0.52 && rx > 0.72) {
        return HagemiTouchZoneTail;
    }
    if (ry >= 0.80) {
        return HagemiTouchZoneFeet;
    }
    return HagemiTouchZoneWeird;
}

- (void)triggerTouchZone:(HagemiTouchZone)zone {
    [self noteUserInteraction];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (prefs.isFaintedByOverfeed) {
        CFTimeInterval nowF = CACurrentMediaTime();
        if (nowF - self.lastZoneTriggerTime < 2.5) return;
        self.lastZoneTriggerTime = nowF;
        [self say:[HagemiLines randomLineForKey:@"fainted_tap" language:prefs.language] duration:3.8];
        return;
    }
    CFTimeInterval nowGate = CACurrentMediaTime();
    CFTimeInterval minGap = (zone == HagemiTouchZoneHead) ? 1.8 : 2.8;
    if (nowGate - self.lastZoneTriggerTime < minGap) {
        return;
    }
    self.lastZoneTriggerTime = nowGate;
    NSString *lang = prefs.language;
    [self stopWalking];
    self.isNapping = NO;

    if (zone == HagemiTouchZoneHead) {
        [self triggerHeadPat];
        return;
    }

    if (zone == HagemiTouchZoneEars) {
        if (self.isSulking) {
            self.isSulking = NO;
            self.pokeCount = 0;
        }
        [self adjustMood:9 energy:2 affinity:2];
        [self.petView overrideState:@"coaxed" duration:3.2];
        [self.petView playGesture:@"squish"];
        [self.petView burstFX:HagemiFXTypeHearts count:4];
        [self say:[HagemiLines randomLineForKey:@"touch_ears" language:lang] duration:3.4];
        return;
    }

    if (zone == HagemiTouchZoneCheek) {
        [self adjustMood:2 energy:0 affinity:1];
        [self.petView overrideState:@"puffed" duration:2.8];
        [self.petView playGesture:@"squish"];
        [self say:[HagemiLines randomLineForKey:@"touch_cheek" language:lang] duration:3.0];
        return;
    }

    if (zone == HagemiTouchZoneFeet) {
        [self adjustMood:4 energy:-2 affinity:1];
        [self.petView overrideState:@"tickled" duration:3.2];
        [self.petView playGesture:@"bounce"];
        [self.petView burstFX:HagemiFXTypeSparkles count:3];
        [self say:[HagemiLines randomLineForKey:@"touch_feet" language:lang] duration:3.2];
        return;
    }

    if (zone == HagemiTouchZoneTail) {
        [self adjustMood:-4 energy:0 affinity:0];
        [self.petView overrideState:@"tail_shock" duration:3.5];
        [self.petView playGesture:@"hop"];
        [self.petView burstFX:HagemiFXTypeAnger count:3];
        [self say:[HagemiLines randomLineForKey:@"touch_tail" language:lang] duration:3.8];
        return;
    }

    // HagemiTouchZoneWeird: wholesome shy tsundere scold!
    CFTimeInterval now = CACurrentMediaTime();
    if (now - self.lastWeirdTouchTime > 25.0) {
        self.weirdTouchCount = 0;
    }
    self.lastWeirdTouchTime = now;
    self.weirdTouchCount++;

    if (self.weirdTouchCount >= 3) {
        self.weirdTouchCount = 0;
        self.isSulking = YES;
        [self adjustMood:-10 energy:0 affinity:0];
        [self.petView setBaseState:@"sulk"];
        [self.petView overrideState:@"redhot" duration:4.0];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:4];
        [self say:[HagemiLines randomLineForKey:@"touch_weird_mad" language:lang] duration:4.2];
    } else {
        [self adjustMood:-3 energy:0 affinity:0];
        [self.petView overrideState:@"shy_scold" duration:3.6];
        [self.petView playGesture:@"hop"];
        [self.petView burstFX:HagemiFXTypeAnger count:2];
        [self say:[HagemiLines randomLineForKey:@"touch_weird" language:lang] duration:3.8];
    }
}

- (void)triggerHeadPat {
    [self noteUserInteraction];
    NSString *lang = [HagemiPrefs sharedPrefs].language;
    [self stopWalking];
    self.isNapping = NO;
    if (self.isSulking) {
        self.isSulking = NO;
        self.pokeCount = 0;
        [self adjustMood:22 energy:0 affinity:2];
        [self.petView overrideState:@"coaxed" duration:2.8];
        [self.petView burstFX:HagemiFXTypeHearts count:4];
        [self say:[HagemiLines randomLineForKey:@"coax" language:lang] duration:3.4];
        [self performSelector:@selector(showForgivenAfterCoax) withObject:nil afterDelay:2.8];
    } else {
        self.pokeCount = MAX(0, self.pokeCount - 2);
        [self adjustMood:8 energy:2 affinity:2];
        [self.petView overrideState:@"petted" duration:3.0];
        [self.petView playGesture:@"squish"];
        [self.petView burstFX:HagemiFXTypeHearts count:4];
        [self say:[HagemiLines randomLineForKey:@"pet" language:lang] duration:3.0];
    }
}

- (void)handlePetPan:(UIPanGestureRecognizer *)gr {
    CGPoint locInPet = [gr locationInView:self.petView];
    CGPoint translation = [gr translationInView:self.view];
    CGPoint velocity = [gr velocityInView:self.view];
    BOOL fainted = [HagemiPrefs sharedPrefs].isFaintedByOverfeed;

    if (gr.state == UIGestureRecognizerStateBegan) {
        [self noteUserInteraction];
        [self stopThrowPhysics];
        [self stopWalking];
        self.isNapping = NO;
        [self closeMenu];

        self.patAccumX = 0;
        self.hasTriggeredStroke = NO;
        self.shakeDirection = 0;
        self.shakeReversals = 0;
        self.lastShakeTime = CACurrentMediaTime();

        if (fainted) {
            self.isStrokingZone = NO;
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
            [self.petView overrideState:@"fainted" duration:3600.0];
            return;
        }

        self.activeTouchZone = [self touchZoneForPoint:locInPet];
        self.strokeStartInView = [gr locationInView:self.view];
        self.strokeLastDir = 0;
        self.strokeReversals = 0;
        // Only Head/Ears support horizontal back-and-forth rubbing; body/belly/tail/feet drag cleanly without misfiring!
        BOOL canStrokeZone = (self.activeTouchZone == HagemiTouchZoneHead || self.activeTouchZone == HagemiTouchZoneEars);
        self.isStrokingZone = (!self.petView.isDocked && canStrokeZone && fabs(velocity.x) > fabs(velocity.y) * 1.5 && fabs(velocity.y) < 110.0);

        if (!self.isStrokingZone) {
            if (self.petView.isDocked) [self undock];
            self.petView.facingLeft = NO;
            [self.petView overrideState:@"dragged" duration:60.0];
            if (arc4random_uniform(3) == 0) {
                [self say:[HagemiLines randomLineForKey:@"grab" language:[HagemiPrefs sharedPrefs].language] duration:2.2];
            }
        }
    } else if (gr.state == UIGestureRecognizerStateChanged) {
        if (fainted) {
            CGPoint c = self.petView.center;
            c.x += translation.x;
            c.y += translation.y;
            self.petView.center = c;
            self.petView.dragVelocityX = 0;
            [gr setTranslation:CGPointZero inView:self.view];
            [self layoutBubble];
            return;
        }

        if (self.isStrokingZone) {
            CGPoint curInView = [gr locationInView:self.view];
            CGFloat netDX = curInView.x - self.strokeStartInView.x;
            CGFloat netDY = curInView.y - self.strokeStartInView.y;
            if (fabs(translation.x) > 2.5) {
                NSInteger dir = (translation.x > 0) ? 1 : -1;
                if (self.strokeLastDir != 0 && dir != self.strokeLastDir) {
                    self.strokeReversals++;
                }
                self.strokeLastDir = dir;
            }
            // If user pulls steadily in one direction or vertically without rubbing back-and-forth, switch seamlessly to drag!
            if (fabs(netDY) > 20.0 || (self.strokeReversals == 0 && fabs(netDX) > 36.0)) {
                self.isStrokingZone = NO;
                self.petView.facingLeft = NO;
                [self.petView overrideState:@"dragged" duration:60.0];
            } else {
                self.patAccumX += fabs(translation.x);
                [gr setTranslation:CGPointZero inView:self.view];
                if (!self.hasTriggeredStroke && self.strokeReversals >= 1 && self.patAccumX > 32.0) {
                    self.hasTriggeredStroke = YES;
                    self.patAccumX = 0;
                    [self triggerTouchZone:self.activeTouchZone];
                }
                return;
            }
        }

        CGPoint c = self.petView.center;
        c.x += translation.x;
        c.y += translation.y;
        self.petView.center = c;
        self.petView.dragVelocityX = velocity.x;
        [gr setTranslation:CGPointZero inView:self.view];
        [self layoutBubble];

        if (fabs(velocity.x) > 420.0) {
            NSInteger dir = velocity.x > 0 ? 1 : -1;
            CFTimeInterval now = CACurrentMediaTime();
            if (self.shakeDirection != 0 && dir != self.shakeDirection && (now - self.lastShakeTime) < 0.35) {
                self.shakeReversals++;
                self.lastShakeTime = now;
            } else if (now - self.lastShakeTime > 0.45) {
                self.shakeReversals = 0;
                self.lastShakeTime = now;
            }
            self.shakeDirection = dir;
        }
    } else if (gr.state == UIGestureRecognizerStateEnded || gr.state == UIGestureRecognizerStateCancelled) {
        if (fainted) {
            self.isStrokingZone = NO;
            self.hasTriggeredStroke = NO;
            self.petView.dragVelocityX = 0;
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
            [self.petView overrideState:@"fainted" duration:3600.0];
            [self clampPetToBounds];
            [self persistPosition];
            return;
        }

        if (self.isStrokingZone) {
            self.isStrokingZone = NO;
            self.hasTriggeredStroke = NO;
            return;
        }

        if (self.shakeReversals >= 4) {
            self.shakeReversals = 0;
            [self adjustMood:-10 energy:-5 affinity:0];
            [self.petView overrideState:@"dizzy" duration:4.0];
            [self.petView burstFX:HagemiFXTypeStars count:5];
            [self say:[HagemiLines randomLineForKey:@"shaken" language:[HagemiPrefs sharedPrefs].language] duration:3.8];
            [self clampPetToBounds];
            [self persistPosition];
            return;
        }

        [self syncBaseStateToEmotion];
        [self.petView overrideState:self.petView.currentState duration:0.05];

        CGSize screen = self.view.bounds.size;
        if (self.petView.center.x <= 32.0) {
            [self dockToSide:@"left"];
            return;
        } else if (self.petView.center.x >= screen.width - 32.0) {
            [self dockToSide:@"right"];
            return;
        }

        CGFloat speed = hypot(velocity.x, velocity.y);
        if (speed > 260.0) {
            self.throwVelocity = CGPointMake(MAX(-1600, MIN(1600, velocity.x)), MAX(-1600, MIN(1600, velocity.y)));
            [self startThrowPhysics];
        } else {
            [self clampPetToBounds];
            [self persistPosition];
        }
    }
}

- (void)startThrowPhysics {
    [self stopThrowPhysics];
    self.throwLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(stepThrow:)];
    [self.throwLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)stopThrowPhysics {
    [self.throwLink invalidate];
    self.throwLink = nil;
}

- (void)stepThrow:(CADisplayLink *)link {
    CGFloat dt = (CGFloat)MIN(0.033, link.duration > 0 ? link.duration : 0.016);
    CGSize screen = self.view.bounds.size;
    CGFloat halfW = self.petView.bounds.size.width * 0.42;
    CGFloat halfH = self.petView.bounds.size.height * 0.48;

    CGPoint c = self.petView.center;
    c.x += self.throwVelocity.x * dt;
    c.y += self.throwVelocity.y * dt;

    if (c.x < halfW) { c.x = halfW; self.throwVelocity = CGPointMake(-self.throwVelocity.x * 0.65, self.throwVelocity.y); }
    if (c.x > screen.width - halfW) { c.x = screen.width - halfW; self.throwVelocity = CGPointMake(-self.throwVelocity.x * 0.65, self.throwVelocity.y); }
    if (c.y < 44.0 + halfH) { c.y = 44.0 + halfH; self.throwVelocity = CGPointMake(self.throwVelocity.x, -self.throwVelocity.y * 0.65); }
    if (c.y > screen.height - 24.0 - halfH) { c.y = screen.height - 24.0 - halfH; self.throwVelocity = CGPointMake(self.throwVelocity.x, -self.throwVelocity.y * 0.65); }

    self.petView.center = c;
    self.petView.dragVelocityX = self.throwVelocity.x;
    [self layoutBubble];

    self.throwVelocity = CGPointMake(self.throwVelocity.x * 0.93, self.throwVelocity.y * 0.93);
    if (hypot(self.throwVelocity.x, self.throwVelocity.y) < 35.0) {
        [self stopThrowPhysics];
        [self persistPosition];
    }
}

#pragma mark - Long Press Quick Menu (1.2.0)

- (void)handlePetLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    [self noteUserInteraction];
    [self openMenu];
}

- (UIButton *)menuButtonWithTitle:(NSString *)title action:(SEL)sel {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    btn.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightMedium];
    [btn setTitle:title forState:UIControlStateNormal];
    [btn setTitleColor:[UIColor labelColor] forState:UIControlStateNormal];
    btn.contentEdgeInsets = UIEdgeInsetsMake(6, 10, 6, 10);
    btn.layer.cornerRadius = 8.0;
    [btn addTarget:self action:sel forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)openMenu {
    for (UIView *v in self.menuStack.arrangedSubviews) {
        [self.menuStack removeArrangedSubview:v];
        [v removeFromSuperview];
    }

    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    BOOL isWinter = [[prefs resolvedOutfitName] isEqualToString:@"winter"];

    NSString *hungerTag = prefs.isFaintedByOverfeed
        ? [NSString stringWithFormat:@"撑死%ld%%", (long)prefs.hungerLevel]
        : (prefs.hungerLevel > 100
           ? [NSString stringWithFormat:@"撑%ld%%", (long)prefs.hungerLevel]
           : (prefs.hungerLevel <= 15
              ? [NSString stringWithFormat:@"饿扁%ld%%", (long)prefs.hungerLevel]
              : [NSString stringWithFormat:@"%ld%%", (long)prefs.hungerLevel]));

    UILabel *statusLbl = [[UILabel alloc] init];
    statusLbl.numberOfLines = 2;
    statusLbl.text = prefs.isFaintedByOverfeed
        ? [NSString stringWithFormat:@"💀 已撑死（饱食 %ld%%）\n长按下方点击复活救救她", (long)prefs.hungerLevel]
        : [NSString stringWithFormat:@"❤️ Lv.%ld · %@\n🍰 饱食 %@ · ⚡ 精力 %ld%%",
           (long)[prefs affinityLevel], [prefs moodStatusBadge], hungerTag, (long)prefs.energyLevel];
    statusLbl.font = [UIFont boldSystemFontOfSize:11.5];
    statusLbl.textColor = prefs.isFaintedByOverfeed
        ? [UIColor systemRedColor]
        : [UIColor colorWithRed:0.52 green:0.42 blue:0.95 alpha:1.0];
    statusLbl.textAlignment = NSTextAlignmentCenter;
    [self.menuStack addArrangedSubview:statusLbl];

    if (prefs.isFaintedByOverfeed) {
        UIButton *reviveBtn = [self menuButtonWithTitle:@"✨ 复活哈基米" action:@selector(menuActionRevive)];
        [reviveBtn setTitleColor:[UIColor systemPinkColor] forState:UIControlStateNormal];
        reviveBtn.titleLabel.font = [UIFont boldSystemFontOfSize:14.5];
        [self.menuStack addArrangedSubview:reviveBtn];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"💤 暂时隐藏 1 小时" action:@selector(menuActionSnooze)]];
    } else {
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"💬 和哈基米聊天" action:@selector(menuActionChat)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🐟 投喂鲷鱼烧" action:@selector(menuActionFeed)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🧋 请喝香芋奶茶" action:@selector(menuActionDrink)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🧶 抛毛线球玩耍" action:@selector(menuActionThrowYarn)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🎮 一起摸鱼打游戏" action:@selector(menuActionGaming)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"💃 表演开心应援舞" action:@selector(menuActionDance)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🔮 今日猫猫运势占卜" action:@selector(menuActionFortune)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:(self.pomodoroActive ? @"🍅 结束专注番茄钟" : @"🍅 开启 25 分钟陪学") action:@selector(menuActionPomodoro)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:(prefs.autoWanderEnabled ? @"🎲 自由随机模式：已开启" : @"🎲 自由随机模式：已关闭") action:@selector(menuActionToggleWander)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🤚 摸摸头" action:@selector(menuActionPat)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"🎭 随机演示动作" action:@selector(menuActionDemoPose)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:(isWinter ? @"👕 切换为默认常服" : @"🧥 切换为贺岁冬装") action:@selector(menuActionToggleOutfit)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:(self.petView.isDocked ? @"📌 取消贴边" : @"📌 贴边隐藏") action:@selector(menuActionToggleDock)]];
        [self.menuStack addArrangedSubview:[self menuButtonWithTitle:@"💤 暂时隐藏 1 小时" action:@selector(menuActionSnooze)]];
    }

    CGSize screen = self.view.bounds.size;
    CGFloat mw = 214.0;
    CGFloat mh = prefs.isFaintedByOverfeed ? 156.0 : MIN(380.0, screen.height - 120.0);
    CGFloat mx = self.petView.center.x;
    mx = MAX(mw * 0.5 + 12, MIN(screen.width - mw * 0.5 - 12, mx));
    CGFloat my = CGRectGetMinY(self.petView.frame) - mh * 0.5 - 10;
    if (my - mh * 0.5 < 48) my = CGRectGetMaxY(self.petView.frame) + mh * 0.5 + 10;
    if (my + mh * 0.5 > screen.height - 24) my = screen.height * 0.5;

    self.menuView.frame = CGRectMake(mx - mw * 0.5, my - mh * 0.5, mw, mh);
    self.menuScroll.contentOffset = CGPointZero;
    self.menuBackdrop.frame = self.view.bounds;
    self.menuBackdrop.hidden = NO;
    [self.view bringSubviewToFront:self.menuBackdrop];
    [self.view bringSubviewToFront:self.menuView];
    self.menuView.hidden = NO;
    self.menuView.alpha = 1.0;
}

- (void)handleBackdropTap {
    if (!self.menuView.hidden) [self closeMenu];
    if (!self.chatContainer.hidden) [self closeChat];
}

- (void)closeMenu {
    self.menuView.hidden = YES;
    if (self.chatContainer.hidden) self.menuBackdrop.hidden = YES;
}

- (void)menuActionChat {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    CGSize screen = self.view.bounds.size;
    CGFloat w = 300.0, h = 116.0;
    self.chatContainer.frame = CGRectMake((screen.width - w) * 0.5, MAX(88.0, screen.height * 0.25), w, h);
    self.menuBackdrop.frame = self.view.bounds;
    self.menuBackdrop.hidden = NO;
    [self.view bringSubviewToFront:self.menuBackdrop];
    [self.view bringSubviewToFront:self.chatContainer];
    self.chatContainer.hidden = NO;
    [self.chatInput becomeFirstResponder];
}

- (void)triggerOverfeedDeath {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    prefs.isFaintedByOverfeed = YES;
    self.chainToken++;
    self.isNapping = NO;
    self.pomodoroActive = NO;
    [self.pomodoroTimer invalidate];
    self.pomodoroTimer = nil;
    [self stopWalking];
    [self stopThrowPhysics];
    if (self.petView.isDocked) [self undock];
    [self closeMenu];
    [self closeChat];
    if (self.yarnBallView) {
        [self.yarnBallView removeFromSuperview];
        self.yarnBallView = nil;
    }
    prefs.energyLevel = 0;
    prefs.moodLevel = 5;
    [prefs saveRuntimeState];

    [self stopWalking];
    [self stopThrowPhysics];
    self.isNapping = NO;
    self.petView.isFainted = YES;
    [self.petView setBaseState:@"fainted"];
    [self.petView overrideState:@"fainted" duration:3600.0];
    [self.petView burstFX:HagemiFXTypeStars count:6];
    [self.petView burstFX:HagemiFXTypeSleepZ count:4];
    [self say:[NSString stringWithFormat:@"💀 饱食度达到 %ld%%！%@",
               (long)prefs.hungerLevel,
               [HagemiLines randomLineForKey:@"overfeed_death" language:prefs.language]] duration:8.0];
}

- (void)menuActionRevive {
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (!prefs.isFaintedByOverfeed) return;

    prefs.isFaintedByOverfeed = NO;
    prefs.hungerLevel = 65;
    prefs.energyLevel = 70;
    prefs.moodLevel = 12;
    [prefs saveRuntimeState];

    self.petView.isFainted = NO;
    self.isSulking = YES;
    self.pokeCount = 6;
    [self.petView setBaseState:@"sulk"];
    [self.petView overrideState:@"puffed" duration:5.5];
    [self.petView playGesture:@"shiver"];
    [self.petView burstFX:HagemiFXTypeAnger count:5];
    [self say:[HagemiLines randomLineForKey:@"revive_angry" language:prefs.language] duration:5.5];
}

- (void)menuActionFeed {
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;

    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *lang = prefs.language;

    if (prefs.isFaintedByOverfeed) {
        [self say:[HagemiLines randomLineForKey:@"fainted_tap" language:lang] duration:3.8];
        return;
    }

    BOOL wasStarving = (prefs.hungerLevel <= 15);
    if (self.isSulking && prefs.hungerLevel < 100) self.isSulking = NO;
    prefs.hungerLevel = MIN(250, prefs.hungerLevel + 30);
    [prefs saveRuntimeState];

    // Overfeed > 200% -> Stuffed to death!
    if (prefs.hungerLevel > 200) {
        [self triggerOverfeedDeath];
        return;
    }

    // 150..200% -> Danger warning!
    if (prefs.hungerLevel >= 150) {
        [self.petView overrideState:@"redhot" duration:4.0];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:3];
        [self say:[NSString stringWithFormat:@"（饱食 %ld%%）%@", (long)prefs.hungerLevel, [HagemiLines randomLineForKey:@"overstuffed_danger" language:lang]] duration:4.5];
        [self adjustMood:-8 energy:-8 affinity:0];
        return;
    }

    // 101..149% -> Overstuffed warning!
    if (prefs.hungerLevel > 100) {
        [self.petView overrideState:@"oops" duration:4.2];
        [self.petView playGesture:@"squish"];
        [self say:[NSString stringWithFormat:@"（饱食 %ld%%）%@", (long)prefs.hungerLevel, [HagemiLines randomLineForKey:@"overstuffed" language:lang]] duration:4.5];
        [self adjustMood:-2 energy:-4 affinity:1];
        return;
    }

    [self.petView overrideState:@"eating" duration:5.2];
    [self.petView playGesture:(wasStarving ? @"bounce" : @"hop")];
    [self.petView burstFX:HagemiFXTypeHearts count:(wasStarving ? 7 : 5)];
    if (wasStarving) [self.petView burstFX:HagemiFXTypeStars count:5];
    [self say:[HagemiLines randomLineForKey:(wasStarving ? @"starving_saved" : @"eat") language:lang] duration:4.2];
    [self adjustMood:(wasStarving ? 25 : 10) energy:(wasStarving ? 18 : 8) affinity:(wasStarving ? 6 : 3)];
}

- (void)menuActionDrink {
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;

    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *lang = prefs.language;

    if (prefs.isFaintedByOverfeed) {
        [self say:[HagemiLines randomLineForKey:@"fainted_tap" language:lang] duration:3.8];
        return;
    }

    CFTimeInterval now = CACurrentMediaTime();
    if (now - self.lastDrinkTime < 180.0) {
        self.recentDrinkCount++;
    } else {
        self.recentDrinkCount = 1;
    }
    self.lastDrinkTime = now;

    if (self.isSulking && prefs.hungerLevel < 100) self.isSulking = NO;
    prefs.hungerLevel = MIN(250, prefs.hungerLevel + 20);
    [prefs saveRuntimeState];

    if (prefs.hungerLevel > 200) {
        [self triggerOverfeedDeath];
        return;
    }
    if (prefs.hungerLevel >= 150) {
        [self.petView overrideState:@"puffed" duration:4.0];
        [self.petView playGesture:@"shiver"];
        [self.petView burstFX:HagemiFXTypeAnger count:2];
        [self say:[NSString stringWithFormat:@"（饱食 %ld%%）%@", (long)prefs.hungerLevel, [HagemiLines randomLineForKey:@"overstuffed_danger" language:lang]] duration:4.2];
        return;
    }

    if (self.recentDrinkCount >= 2) {
        self.recentDrinkCount = 0;
        [self.petView overrideState:@"dancing" duration:5.5];
        [self.petView playGesture:@"spin"];
        [self.petView burstFX:HagemiFXTypeStars count:6];
        [self.petView burstFX:HagemiFXTypeHearts count:4];
        [self say:[HagemiLines randomLineForKey:@"sugar_rush" language:lang] duration:4.5];
        [self adjustMood:16 energy:20 affinity:3];
        return;
    }

    [self.petView overrideState:@"drinking" duration:5.5];
    [self.petView playGesture:@"squish"];
    [self.petView burstFX:HagemiFXTypeHearts count:4];
    [self.petView burstFX:HagemiFXTypeSparkles count:3];
    [self say:[HagemiLines randomLineForKey:@"drink" language:lang] duration:4.2];
    [self adjustMood:12 energy:10 affinity:3];
}

- (void)menuActionThrowYarn {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;

    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (prefs.hungerLevel <= 12) {
        [self.petView overrideState:@"tired" duration:3.8];
        [self say:[HagemiLines randomLineForKey:@"starving_no_energy" language:prefs.language] duration:4.0];
        return;
    }

    CGSize screen = self.view.bounds.size;
    CGFloat halfW = self.petView.bounds.size.width * 0.45;
    CGFloat halfH = self.petView.bounds.size.height * 0.48;
    CGFloat minX = halfW + 16.0;
    CGFloat maxX = MAX(minX + 20.0, screen.width - halfW - 16.0);
    CGFloat minY = 90.0 + halfH;
    CGFloat maxY = MAX(minY + 20.0, screen.height - 60.0 - halfH);

    CGPoint target = CGPointMake(minX + ((CGFloat)arc4random_uniform(1000) / 1000.0) * (maxX - minX),
                                 minY + ((CGFloat)arc4random_uniform(1000) / 1000.0) * (maxY - minY));
    if (hypot(target.x - self.petView.center.x, target.y - self.petView.center.y) < 120.0) {
        target.x = (self.petView.center.x < screen.width * 0.5) ? (maxX - 20.0) : (minX + 20.0);
    }

    UILabel *ball = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 36, 36)];
    ball.text = @"🧶";
    ball.font = [UIFont systemFontOfSize:28.0];
    ball.textAlignment = NSTextAlignmentCenter;
    ball.center = target;
    ball.userInteractionEnabled = NO;
    [self.view insertSubview:ball belowSubview:self.petView];
    self.yarnBallView = ball;

    CABasicAnimation *spin = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
    spin.fromValue = @0;
    spin.toValue = @(M_PI * 2.0);
    spin.duration = 0.85;
    spin.repeatCount = HUGE_VALF;
    [ball.layer addAnimation:spin forKey:@"yarnSpin"];

    [self say:[HagemiLines randomLineForKey:@"play_throw" language:prefs.language] duration:2.2];
    [self walkToPoint:target purpose:HagemiWalkPurposeToyChase];
}

- (void)menuActionGaming {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;

    self.chainToken++;
    NSNumber *tok = @(self.chainToken);
    [self.petView overrideState:@"gaming" duration:6.0];
    [self.petView playGesture:@"squish"];
    [self.petView burstFX:HagemiFXTypeSparkles count:4];
    [self say:[HagemiLines randomLineForKey:@"gaming" language:[HagemiPrefs sharedPrefs].language] duration:3.8];
    [self adjustMood:4 energy:-4 affinity:2];
    [self performSelector:@selector(chainStepFinishGame:) withObject:tok afterDelay:5.6];
}

- (void)menuActionDance {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;

    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (prefs.hungerLevel <= 12) {
        [self.petView overrideState:@"tired" duration:3.8];
        [self say:[HagemiLines randomLineForKey:@"starving_no_energy" language:prefs.language] duration:4.0];
        return;
    }

    [self.petView overrideState:@"dancing" duration:5.5];
    [self.petView playGesture:@"spin"];
    [self.petView burstFX:HagemiFXTypeNotes count:4];
    [self.petView burstFX:HagemiFXTypeSparkles count:5];
    [self say:[HagemiLines randomLineForKey:@"dance" language:prefs.language] duration:4.2];
    [self adjustMood:10 energy:-6 affinity:2];
}

- (void)menuActionFortune {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;
    [self.petView overrideState:@"proud" duration:5.0];
    [self.petView playGesture:@"hop"];
    [self.petView burstFX:HagemiFXTypeStars count:6];
    [self say:[HagemiLines randomLineForKey:@"fortune" language:[HagemiPrefs sharedPrefs].language] duration:5.5];
    [self adjustMood:4 energy:0 affinity:1];
}

- (void)menuActionPomodoro {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (self.pomodoroActive) {
        self.pomodoroActive = NO;
        [self.pomodoroTimer invalidate];
        self.pomodoroTimer = nil;
        if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
        } else {
            [self syncBaseStateToEmotion];
        }
        [self say:[HagemiLines randomLineForKey:@"pomodoro_cancel" language:prefs.language] duration:3.0];
        return;
    }

    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;
    self.pomodoroActive = YES;
    self.pomodoroEndTime = [[NSDate date] timeIntervalSince1970] + 25.0 * 60.0;
    [self.pomodoroTimer invalidate];
    self.pomodoroTimer = [NSTimer scheduledTimerWithTimeInterval:15.0 target:self selector:@selector(checkPomodoro) userInfo:nil repeats:YES];

    [self.petView setBaseState:@"writing"];
    [self.petView playGesture:@"hop"];
    [self.petView burstFX:HagemiFXTypeSparkles count:4];
    [self say:[HagemiLines randomLineForKey:@"pomodoro_start" language:prefs.language] duration:4.5];
}

- (void)checkPomodoro {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if (!self.pomodoroActive) return;
    if ([[NSDate date] timeIntervalSince1970] >= self.pomodoroEndTime) {
        self.pomodoroActive = NO;
        [self.pomodoroTimer invalidate];
        self.pomodoroTimer = nil;
        [self adjustMood:15 energy:-8 affinity:8];
        [self.petView overrideState:@"dancing" duration:6.5];
        [self.petView playGesture:@"bounce"];
        [self.petView burstFX:HagemiFXTypeStars count:6];
        [self.petView burstFX:HagemiFXTypeHearts count:5];
        [self say:[HagemiLines randomLineForKey:@"pomodoro_done" language:[HagemiPrefs sharedPrefs].language] duration:6.5];
    }
}

- (void)menuActionToggleWander {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    prefs.autoWanderEnabled = !prefs.autoWanderEnabled;
    [prefs saveRuntimeState];
    if (!prefs.autoWanderEnabled) {
        [self stopWalking];
        self.isNapping = NO;
        if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) {
            self.petView.isFainted = YES;
            [self.petView setBaseState:@"fainted"];
        } else {
            [self syncBaseStateToEmotion];
        }
        [self say:@"好哒，已关闭自由随机模式，本喵乖乖待在原地不动啦~" duration:3.0];
    } else {
        [self scheduleNextAutonomousDecision];
        [self say:[HagemiLines randomLineForKey:@"wander_start" language:prefs.language] duration:3.2];
    }
}

- (void)menuActionPat {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self closeMenu];
    [self triggerHeadPat];
}

- (void)menuActionToggleOutfit {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    BOOL isWinter = [[prefs resolvedOutfitName] isEqualToString:@"winter"];
    NSString *next = isWinter ? @"default" : @"winter";
    [prefs setValue:next forPrefKey:@"outfitMode"];
    [[HagemiRigLoader sharedLoader] clearCache];
    [self.petView refreshOutfitAndSize];
    [self.petView playGesture:@"spin"];
    [self.petView burstFX:HagemiFXTypeSparkles count:5];
    [self say:[HagemiLines randomLineForKey:(isWinter ? @"default_on" : @"winter_on") language:prefs.language] duration:3.2];
}

- (void)menuActionDemoPose {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) [self undock];
    [self stopWalking];
    self.isNapping = NO;
    NSArray *demos = @[@"eating", @"drinking", @"gaming", @"dancing", @"playing", @"writing", @"reading", @"running", @"searching", @"drawing", @"fest_spring", @"hum", @"stretch", @"sleeping", @"proud"];
    NSString *pick = demos[arc4random_uniform((uint32_t)demos.count)];
    [self.petView overrideState:pick duration:5.5];
    [self.petView playGesture:@"hop"];
    if ([pick isEqualToString:@"sleeping"]) [self.petView burstFX:HagemiFXTypeSleepZ count:3];
    else if ([pick isEqualToString:@"dancing"] || [pick isEqualToString:@"hum"]) [self.petView burstFX:HagemiFXTypeNotes count:4];
    else [self.petView burstFX:HagemiFXTypeSparkles count:4];
}

- (void)menuActionToggleDock {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    [self closeMenu];
    if (self.petView.isDocked) {
        [self undock];
        CGSize screen = self.view.bounds.size;
        self.petView.center = CGPointMake(screen.width * 0.5, self.petView.center.y);
        [self clampPetToBounds];
        [self persistPosition];
    } else {
        NSString *side = (self.petView.center.x < self.view.bounds.size.width * 0.5) ? @"left" : @"right";
        [self dockToSide:side];
    }
}

- (void)finishSnooze {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    prefs.hiddenUntil = [[NSDate date] timeIntervalSince1970] + 3600.0;
    [prefs saveRuntimeState];
    [self updateVisibility];
}

- (void)menuActionSnooze {
    [self noteUserInteraction];
    [self closeMenu];
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    [self say:[HagemiLines randomLineForKey:@"bye" language:prefs.language] duration:1.4];
    [self performSelector:@selector(finishSnooze) withObject:nil afterDelay:1.4];
}

#pragma mark - Silent Gemini Chat

- (void)closeChat {
    [self.chatInput resignFirstResponder];
    self.chatContainer.hidden = YES;
    if (self.menuView.hidden) self.menuBackdrop.hidden = YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [self sendChatMessage];
    return YES;
}

- (void)sendChatMessage {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    [self noteUserInteraction];
    NSString *text = [self.chatInput.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (text.length == 0) return;
    self.chatInput.text = @"";
    [self closeChat];

    [self.petView overrideState:@"thinking" duration:20.0];
    [self say:@"思考中喵……" duration:20.0];
    [[HagemiChatClient sharedClient] sendMessage:text];
}

- (void)hagemiChatDidReceiveMood:(nullable NSString *)mood
                           reply:(nullable NSString *)reply
                           error:(nullable NSString *)err {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if (err) {
        [self.petView overrideState:@"oops" duration:3.5];
        [self say:[NSString stringWithFormat:@"喵呜，请求失败了：%@", err] duration:4.5];
        return;
    }
    NSString *pose = [HagemiLines poseForMood:mood ?: @"happy"];
    [self.petView overrideState:pose duration:5.0];
    [self.petView playGesture:@"hop"];
    [self.petView burstFX:HagemiFXTypeSparkles count:3];
    [self say:reply duration:6.0];
    [self adjustMood:6 energy:0 affinity:2];
}

#pragma mark - Ambient Greetings & Natural Stat Evolution

- (void)playGreeting {
    if ([HagemiPrefs sharedPrefs].isFaintedByOverfeed) return;
    if (self.overlayWindow.hidden) return;
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *fest = [HagemiLines festivalKeyForCurrentDate];
    NSString *key = fest ?: [HagemiLines greetingKeyForCurrentTime];
    [self.petView overrideState:key duration:4.5];
    [self.petView playGesture:@"hop"];
    [self say:[HagemiLines randomLineForKey:key language:prefs.language] duration:4.5];
}

- (void)ambientTick {
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    if (prefs.hiddenUntil > 0 && [[NSDate date] timeIntervalSince1970] >= prefs.hiddenUntil) {
        prefs.hiddenUntil = 0;
        [prefs saveRuntimeState];
        [self updateVisibility];
    }

    if (prefs.isFaintedByOverfeed) return;

    // Natural stat evolution every minute:
    // - Overstuffed digests faster (-3/min); normal hunger decays gently (-1 every ~2 mins)
    if (prefs.hungerLevel > 100) {
        prefs.hungerLevel = MAX(96, prefs.hungerLevel - 3);
    } else if (arc4random_uniform(2) == 0 && prefs.hungerLevel > 0) {
        prefs.hungerLevel = MAX(0, prefs.hungerLevel - 1);
    }

    // - Mood gently drifts downward if starving or neglected for > 5 mins
    CFTimeInterval idleSec = CACurrentMediaTime() - self.lastInteractionTime;
    if (prefs.hungerLevel <= 15) {
        prefs.moodLevel = MAX(10, prefs.moodLevel - 2);
    } else if (idleSec > 300.0 && prefs.moodLevel > 38 && arc4random_uniform(2) == 0) {
        prefs.moodLevel = MAX(35, prefs.moodLevel - 1);
    }

    // - Energy gently recovers when resting/idle, decays very slowly otherwise
    if (self.isNapping) {
        prefs.energyLevel = MIN(100, prefs.energyLevel + 4);
    } else if (arc4random_uniform(3) == 0 && prefs.energyLevel > 10) {
        prefs.energyLevel = MAX(10, prefs.energyLevel - 1);
    }

    [prefs saveRuntimeState];
    [self syncBaseStateToEmotion];

    if (self.overlayWindow.hidden || self.petView.isDocked || self.isSulking || self.pomodoroActive || self.isNapping) return;

    if (prefs.hungerLevel <= 15 && arc4random_uniform(4) == 0) {
        [self.petView overrideState:@"tired" duration:4.2];
        [self say:[HagemiLines randomLineForKey:@"starving_plea" language:prefs.language] duration:4.6];
        return;
    }

    if (arc4random_uniform(10) == 0) {
        NSInteger hour = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];
        NSString *key = (hour >= 1 && hour < 5) ? @"late_night" : @"idle_ponder";
        [self say:[HagemiLines randomLineForKey:key language:prefs.language] duration:4.5];
    }
}

@end
