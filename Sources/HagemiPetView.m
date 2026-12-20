#import "HagemiPetView.h"
#import "HagemiRigLoader.h"
#import "HagemiPrefs.h"
#import <QuartzCore/QuartzCore.h>

@interface HagemiPetView ()

@property (nonatomic, strong) UIView *rigContainer;
@property (nonatomic, strong) UIImageView *tailView;
@property (nonatomic, strong) UIImageView *bodyView;
@property (nonatomic, strong) UIImageView *blinkView;
@property (nonatomic, strong) HagemiFXView *fxView;

@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic, assign) CFTimeInterval lastTimestamp;
@property (nonatomic, assign) CGFloat elapsed;

@property (nonatomic, copy) NSString *baseState;
@property (nonatomic, copy, nullable) NSString *overrideStateName;
@property (nonatomic, assign) CFTimeInterval overrideUntil;

@property (nonatomic, strong, nullable) HagemiPoseBundle *activeBundle;
@property (nonatomic, copy) NSString *activePoseKey;
@property (nonatomic, assign) CGSize lastLaidOutSize;

// Pose cycling & idle vignettes
@property (nonatomic, assign) NSInteger idleIndex;
@property (nonatomic, assign) CGFloat idleSwapClock;
@property (nonatomic, assign) CGFloat nextVignetteIn;

// Tail physics (accumulated phase avoids frequency-jump shaking)
@property (nonatomic, assign) CGFloat tailPhase;
@property (nonatomic, assign) CGFloat curTailAmp;
@property (nonatomic, assign) CGFloat curTailFreq;
@property (nonatomic, assign) CGFloat tailDragAngle;

// Natural blinking
@property (nonatomic, assign) CGFloat blinkTimer;
@property (nonatomic, assign) CGFloat nextBlinkInterval;
@property (nonatomic, assign) BOOL isBlinking;
@property (nonatomic, assign) BOOL pendingDoubleBlink;

// Active gesture overlay
@property (nonatomic, copy, nullable) NSString *activeGesture;
@property (nonatomic, assign) CFTimeInterval gestureStart;
@property (nonatomic, assign) CFTimeInterval gestureDuration;

@end

@implementation HagemiPetView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;

        _baseState = @"idle";
        _curTailAmp = 0.12;
        _curTailFreq = 0.55;
        _nextBlinkInterval = 2.4;
        _nextVignetteIn = 95.0;

        _rigContainer = [[UIView alloc] initWithFrame:self.bounds];
        _rigContainer.userInteractionEnabled = NO;
        _rigContainer.clipsToBounds = NO;
        [self addSubview:_rigContainer];

        _tailView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _tailView.contentMode = UIViewContentModeScaleToFill;
        _tailView.userInteractionEnabled = NO;
        [_rigContainer addSubview:_tailView];

        _bodyView = [[UIImageView alloc] initWithFrame:self.bounds];
        _bodyView.contentMode = UIViewContentModeScaleAspectFit;
        _bodyView.userInteractionEnabled = NO;
        [_rigContainer addSubview:_bodyView];

        _blinkView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _blinkView.contentMode = UIViewContentModeScaleToFill;
        _blinkView.hidden = YES;
        _blinkView.userInteractionEnabled = NO;
        [_rigContainer addSubview:_blinkView];

        _fxView = [[HagemiFXView alloc] initWithFrame:self.bounds];
        [self addSubview:_fxView];

        [self applyPoseForState:@"idle"];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (CGSizeEqualToSize(self.bounds.size, self.lastLaidOutSize)) return;
    self.lastLaidOutSize = self.bounds.size;
    self.fxView.frame = self.bounds;
    if (self.activeBundle) {
        [self layoutLayersForBundle:self.activeBundle];
    }
}

- (NSString *)currentState {
    if (self.overrideStateName && CACurrentMediaTime() < self.overrideUntil) {
        return self.overrideStateName;
    }
    return self.baseState ?: @"idle";
}

- (void)startAnimating {
    if (self.displayLink) return;
    self.lastTimestamp = CACurrentMediaTime();
    self.displayLink = [CADisplayLink displayLinkWithTarget:self selector:@selector(step:)];
    self.displayLink.preferredFramesPerSecond = 30;
    [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop] forMode:NSRunLoopCommonModes];
}

- (void)stopAnimating {
    [self.displayLink invalidate];
    self.displayLink = nil;
}

- (void)setBaseState:(NSString *)state {
    if (self.isFainted && ![state isEqualToString:@"fainted"]) return;
    _baseState = [state copy] ?: @"idle";
    if (!self.overrideStateName || CACurrentMediaTime() >= self.overrideUntil) {
        [self applyPoseForState:_baseState];
    }
}

- (void)overrideState:(NSString *)state duration:(NSTimeInterval)duration {
    if (self.isFainted && ![state isEqualToString:@"fainted"]) return;
    self.overrideStateName = [state copy];
    self.overrideUntil = CACurrentMediaTime() + duration;
    [self applyPoseForState:state];
}

- (void)playGesture:(NSString *)gestureName {
    if (self.isFainted) return;
    self.activeGesture = [gestureName copy];
    self.gestureStart = CACurrentMediaTime();
    if ([gestureName isEqualToString:@"bounce"]) self.gestureDuration = 0.95;
    else if ([gestureName isEqualToString:@"spin"]) self.gestureDuration = 0.90;
    else if ([gestureName isEqualToString:@"shiver"]) self.gestureDuration = 0.65;
    else if ([gestureName isEqualToString:@"squish"]) self.gestureDuration = 0.42;
    else self.gestureDuration = 0.56; // hop
}

- (void)burstFX:(HagemiFXType)type count:(NSInteger)count {
    if (self.isFainted) return;
    CGPoint pt = CGPointMake(CGRectGetMidX(self.bounds), self.bounds.size.height * 0.28);
    [self.fxView burst:type atPoint:pt count:count];
}

- (void)refreshOutfitAndSize {
    self.activePoseKey = nil;
    self.alpha = [HagemiPrefs sharedPrefs].petOpacity;
    [self applyPoseForState:[self currentState]];
}

- (NSString *)poseNameForState:(NSString *)state {
    if ([state isEqualToString:@"idle"]) {
        NSArray *cycle = @[@"idle", @"idle-2", @"idle-3"];
        return cycle[self.idleIndex % cycle.count];
    }
    if ([state isEqualToString:@"petted"]) return @"pat";
    if ([state isEqualToString:@"dragged"]) return @"surprised";
    if ([state isEqualToString:@"dockLeft"]) return @"edge_left";
    if ([state isEqualToString:@"dockLeftPeek"]) return @"edge_left_peek";
    if ([state isEqualToString:@"dockRight"]) return @"edge_right";
    if ([state isEqualToString:@"dockRightPeek"]) return @"edge_right_peek";
    if ([state isEqualToString:@"gift"]) return @"update";
    if ([state isEqualToString:@"compacting"]) return @"compact";
    return state;
}

- (void)applyPoseForState:(NSString *)state {
    NSString *poseName = [self poseNameForState:state];
    NSString *outfit = [[HagemiPrefs sharedPrefs] resolvedOutfitName];
    NSString *key = [NSString stringWithFormat:@"%@:%@", outfit, poseName];
    if ([key isEqualToString:self.activePoseKey]) return;

    HagemiPoseBundle *bundle = [[HagemiRigLoader sharedLoader] loadPose:poseName outfit:outfit];
    if (!bundle) return;

    self.activePoseKey = key;
    self.activeBundle = bundle;

    self.bodyView.image = bundle.bodyImage;
    self.tailView.image = bundle.tailImage;
    self.tailView.hidden = (bundle.tailImage == nil);
    self.blinkView.image = bundle.blinkImage;
    self.blinkView.hidden = YES;
    self.isBlinking = NO;

    [self layoutLayersForBundle:bundle];
}

- (void)layoutLayersForBundle:(HagemiPoseBundle *)bundle {
    CGSize viewSize = self.bounds.size;
    if (viewSize.width <= 1 || viewSize.height <= 1 || bundle.sourceSize.height <= 1) return;

    CGFloat scale = viewSize.height / bundle.sourceSize.height;
    CGFloat drawW = bundle.sourceSize.width * scale;
    CGFloat drawH = viewSize.height;
    CGFloat drawX = (viewSize.width - drawW) * 0.5;

    if ([bundle.poseName hasPrefix:@"edge_left"]) {
        drawX = 0.0;
    } else if ([bundle.poseName hasPrefix:@"edge_right"]) {
        drawX = viewSize.width - drawW;
    }

    self.rigContainer.layer.transform = CATransform3DIdentity;
    self.rigContainer.frame = self.bounds;
    self.bodyView.frame = CGRectMake(drawX, 0, drawW, drawH);

    if (bundle.tailImage && !CGRectIsEmpty(bundle.tailRect)) {
        CGRect tSrc = bundle.tailRect;
        CGRect tFrame = CGRectMake(drawX + tSrc.origin.x * scale,
                                   tSrc.origin.y * scale,
                                   tSrc.size.width * scale,
                                   tSrc.size.height * scale);
        CGFloat ax = (bundle.tailRoot.x - tSrc.origin.x) / MAX(1.0, tSrc.size.width);
        CGFloat ay = (bundle.tailRoot.y - tSrc.origin.y) / MAX(1.0, tSrc.size.height);
        ax = MAX(0.0, MIN(1.0, ax));
        ay = MAX(0.0, MIN(1.0, ay));

        self.tailView.layer.transform = CATransform3DIdentity;
        self.tailView.layer.anchorPoint = CGPointMake(ax, ay);
        self.tailView.frame = tFrame;
    }

    if (bundle.blinkImage) {
        CGSize bSz = bundle.blinkImage.size;
        self.blinkView.frame = CGRectMake(drawX + bundle.blinkOrigin.x * scale,
                                          bundle.blinkOrigin.y * scale,
                                          bSz.width * scale,
                                          bSz.height * scale);
    }
}

- (void)step:(CADisplayLink *)link {
    CFTimeInterval now = link.timestamp;
    CGFloat dt = (CGFloat)MIN(0.05, MAX(0.001, now - self.lastTimestamp));
    self.lastTimestamp = now;
    self.elapsed += dt;

    if (self.overrideStateName && now >= self.overrideUntil) {
        self.overrideStateName = nil;
        [self applyPoseForState:self.baseState];
    }

    NSString *state = [self currentState];

    // Idle pose rotation (every 26s) + rich silent vignettes including new 1.1.0 actions
    if (self.isFainted) {
        if (![self.baseState isEqualToString:@"fainted"]) {
            self.baseState = @"fainted";
        }
        self.overrideStateName = nil;
        self.activeGesture = nil;
        self.dragVelocityX = 0;
        [self applyPoseForState:@"fainted"];
        self.rigContainer.layer.transform = CATransform3DIdentity;
        self.rigContainer.alpha = 1.0;
        if (!self.blinkView.hidden) { self.blinkView.hidden = YES; self.isBlinking = NO; }
        if (!self.tailView.hidden) { self.tailView.hidden = YES; }
        return;
    }
    if (self.rigContainer.alpha < 0.99) self.rigContainer.alpha = 1.0;

    if ([state isEqualToString:@"idle"] && !self.isDocked) {
        self.idleSwapClock += dt;
        if (self.idleSwapClock >= 60.0) {
            self.idleSwapClock = 0;
            self.idleIndex++;
            [self applyPoseForState:@"idle"];
        }
        if ([HagemiPrefs sharedPrefs].enableIdleVignettes) {
            self.nextVignetteIn -= dt;
            if (self.nextVignetteIn <= 0) {
                self.nextVignetteIn = 120.0 + (CGFloat)arc4random_uniform(65);
                NSArray *pool = @[@"hum", @"stretch", @"yawn", @"float"];
                NSString *pick = pool[arc4random_uniform((uint32_t)pool.count)];
                [self overrideState:pick duration:4.2];
                if ([pick isEqualToString:@"hum"]) [self burstFX:HagemiFXTypeNotes count:2];
                else if ([pick isEqualToString:@"float"]) [self burstFX:HagemiFXTypeSparkles count:2];
            }
        }
    }

    // Target tail & motion parameters
    CGFloat targetAmp = 0.14;
    CGFloat targetFreq = 0.55;
    CGFloat floatStrength = self.isDocked ? 0.0 : 0.45;
    CGFloat shakeX = 0.0;
    CGFloat wobbleRot = 0.0;
    CGFloat extraBob = 0.0;

    if ([state isEqualToString:@"petted"] || [state isEqualToString:@"happy"] || [state isEqualToString:@"forgiven"]) {
        targetAmp = 0.34; targetFreq = 1.2;
    } else if ([state isEqualToString:@"dancing"]) {
        targetAmp = 0.42; targetFreq = 2.0; floatStrength = 0.85;
        wobbleRot = sinf(self.elapsed * 5.2f) * 0.085f;
        extraBob = -fabsf(sinf(self.elapsed * 5.2f)) * 9.0f;
    } else if ([state isEqualToString:@"playing"]) {
        targetAmp = 0.38; targetFreq = 1.8; floatStrength = 0.5;
        wobbleRot = sinf(self.elapsed * 4.4f) * 0.06f;
        extraBob = -fabsf(sinf(self.elapsed * 4.4f)) * 5.0f;
    } else if ([state isEqualToString:@"eating"]) {
        targetAmp = 0.28; targetFreq = 1.3; floatStrength = 0.3;
        extraBob = sinf(self.elapsed * 7.0f) * 1.8f;
    } else if ([state isEqualToString:@"drinking"]) {
        targetAmp = 0.18; targetFreq = 0.7; floatStrength = 0.55;
        wobbleRot = sinf(self.elapsed * 2.0f) * 0.025f;
    } else if ([state isEqualToString:@"gaming"]) {
        targetAmp = 0.24; targetFreq = 1.5; floatStrength = 0.2;
        wobbleRot = sinf(self.elapsed * 6.0f) * 0.03f;
    } else if ([state isEqualToString:@"puffed"] || [state isEqualToString:@"annoyed"]) {
        targetAmp = 0.45; targetFreq = 2.1; floatStrength = 0.1;
    } else if ([state isEqualToString:@"redhot"]) {
        targetAmp = 0.55; targetFreq = 2.8; floatStrength = 0.05;
        shakeX = sinf(self.elapsed * 55.0f) * 2.5f;
    } else if ([state isEqualToString:@"sulk"] || [state isEqualToString:@"tired"]) {
        targetAmp = 0.06; targetFreq = 0.3; floatStrength = 0.05;
    } else if ([state isEqualToString:@"sleeping"]) {
        targetAmp = 0.04; targetFreq = 0.16; floatStrength = 0.7;
    } else if ([state isEqualToString:@"dizzy"]) {
        targetAmp = 0.22; targetFreq = 1.0;
        wobbleRot = sinf(self.elapsed * 6.5f) * 0.10f;
    } else if ([state isEqualToString:@"dragged"]) {
        targetAmp = 0.25; targetFreq = 1.2; floatStrength = 0.0;
    } else if ([state isEqualToString:@"float"]) {
        targetAmp = 0.18; targetFreq = 0.45; floatStrength = 1.0;
    } else if ([state isEqualToString:@"writing"] || [state isEqualToString:@"running"]) {
        targetAmp = 0.26; targetFreq = 1.4;
        if ([state isEqualToString:@"running"]) {
            extraBob = -fabsf(sinf(self.elapsed * 10.0f)) * 6.5f;
        }
    }

    CGFloat k = MIN(1.0, dt * 6.0);
    self.curTailAmp += (targetAmp - self.curTailAmp) * k;
    self.curTailFreq += (targetFreq - self.curTailFreq) * k;
    self.tailPhase += dt * self.curTailFreq * (CGFloat)(M_PI * 2.0);
    if (self.tailPhase > M_PI * 200.0) self.tailPhase -= M_PI * 200.0;

    CGFloat targetDragAngle = MAX(-0.35, MIN(0.35, -self.dragVelocityX * 0.00045));
    self.tailDragAngle += (targetDragAngle - self.tailDragAngle) * MIN(1.0, dt * 10.0);
    self.dragVelocityX *= 0.85;

    if (!self.tailView.hidden) {
        CGFloat angle = sinf((float)self.tailPhase) * self.curTailAmp + self.tailDragAngle;
        self.tailView.layer.transform = CATransform3DMakeRotation(angle, 0, 0, 1);
    }

    CGFloat bobY = sinf(self.elapsed * 1.6f) * (1.5f + floatStrength * 5.0f) + extraBob;
    CGFloat breath = sinf(self.elapsed * 2.1f) * 0.012f;
    CGFloat scaleX = 1.0 - breath * 0.5;
    CGFloat scaleY = 1.0 + breath;
    CGFloat rot = wobbleRot + MAX(-0.14, MIN(0.14, self.dragVelocityX * 0.00022));

    if (self.activeGesture) {
        CGFloat p = (CGFloat)((now - self.gestureStart) / MAX(0.1, self.gestureDuration));
        if (p >= 1.0) {
            self.activeGesture = nil;
        } else {
            CGFloat hump = sinf((float)(M_PI * p));
            if ([self.activeGesture isEqualToString:@"hop"]) {
                bobY -= 28.0f * hump;
                scaleY += 0.05f * hump;
                scaleX -= 0.03f * hump;
            } else if ([self.activeGesture isEqualToString:@"bounce"]) {
                CGFloat q = fmodf(p * 2.0f, 1.0f);
                CGFloat big = p < 0.5f ? 1.0f : 0.6f;
                bobY -= 26.0f * big * sinf((float)(M_PI * q));
            } else if ([self.activeGesture isEqualToString:@"squish"]) {
                scaleY -= 0.09f * hump;
                scaleX += 0.07f * hump;
            } else if ([self.activeGesture isEqualToString:@"shiver"]) {
                shakeX += sinf(self.elapsed * 65.0f) * 3.5f * (1.0f - p);
            } else if ([self.activeGesture isEqualToString:@"spin"]) {
                rot += (CGFloat)(M_PI * 2.0) * p;
                bobY -= 32.0f * hump;
            }
        }
    }

    CGFloat mirrorX = (self.facingLeft && !self.isDocked) ? -1.0 : 1.0;

    CATransform3D t = CATransform3DIdentity;
    t = CATransform3DTranslate(t, shakeX, bobY, 0);
    t = CATransform3DRotate(t, rot, 0, 0, 1);
    t = CATransform3DScale(t, scaleX * mirrorX, scaleY, 1.0);
    self.rigContainer.layer.transform = t;

    BOOL allowBlink = (self.activeBundle.blinkImage != nil) && ![state isEqualToString:@"sleeping"];
    if (allowBlink) {
        self.blinkTimer += dt;
        if (!self.isBlinking && self.blinkTimer >= self.nextBlinkInterval) {
            self.isBlinking = YES;
            self.blinkTimer = 0;
            self.blinkView.hidden = NO;
            self.pendingDoubleBlink = (!self.pendingDoubleBlink && arc4random_uniform(5) == 0);
        } else if (self.isBlinking && self.blinkTimer >= 0.13) {
            self.isBlinking = NO;
            self.blinkTimer = 0;
            self.blinkView.hidden = YES;
            self.nextBlinkInterval = self.pendingDoubleBlink ? 0.14 : (2.0 + (CGFloat)arc4random_uniform(32) / 10.0);
        }
    } else if (!self.blinkView.hidden) {
        self.blinkView.hidden = YES;
        self.isBlinking = NO;
    }
}

@end
