#import "HagemiFXView.h"
#import "HagemiPrefs.h"
#import <QuartzCore/QuartzCore.h>

@implementation HagemiFXView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
    }
    return self;
}

- (void)removeParticleView:(UIView *)v {
    [v removeFromSuperview];
}

- (void)burst:(HagemiFXType)type atPoint:(CGPoint)origin count:(NSInteger)count {
    if (![HagemiPrefs sharedPrefs].enableParticles) return;
    NSString *glyph = @"✦";
    UIColor *color = [UIColor colorWithRed:0.65 green:0.55 blue:1.0 alpha:1.0];

    switch (type) {
        case HagemiFXTypeHearts:
            glyph = @"♥";
            color = [UIColor colorWithRed:1.0 green:0.42 blue:0.62 alpha:1.0];
            break;
        case HagemiFXTypeSparkles:
            glyph = @"✦";
            color = [UIColor colorWithRed:1.0 green:0.84 blue:0.38 alpha:1.0];
            break;
        case HagemiFXTypeNotes:
            glyph = @"♪";
            color = [UIColor colorWithRed:0.54 green:0.76 blue:1.0 alpha:1.0];
            break;
        case HagemiFXTypeStars:
            glyph = @"★";
            color = [UIColor colorWithRed:1.0 green:0.80 blue:0.25 alpha:1.0];
            break;
        case HagemiFXTypeAnger:
            glyph = @"💢";
            color = [UIColor systemRedColor];
            break;
        case HagemiFXTypeSleepZ:
            glyph = @"z";
            color = [UIColor colorWithRed:0.70 green:0.78 blue:1.0 alpha:1.0];
            break;
    }

    for (NSInteger i = 0; i < count; i++) {
        UILabel *p = [[UILabel alloc] init];
        p.text = glyph;
        p.textColor = color;
        CGFloat fontSize = 13.0 + (CGFloat)arc4random_uniform(7);
        p.font = [UIFont boldSystemFontOfSize:fontSize];
        [p sizeToFit];

        CGFloat jitterX = ((CGFloat)arc4random_uniform(40) - 20.0);
        CGFloat jitterY = ((CGFloat)arc4random_uniform(24) - 12.0);
        CGPoint startPt = CGPointMake(origin.x + jitterX, origin.y + jitterY);
        p.center = startPt;
        [self addSubview:p];

        CGFloat dx = ((CGFloat)arc4random_uniform(68) - 34.0);
        CGFloat dy = -(34.0 + (CGFloat)arc4random_uniform(40));
        CFTimeInterval delay = i * 0.055;
        CFTimeInterval duration = 0.95 + ((CGFloat)arc4random_uniform(35) / 100.0);

        CABasicAnimation *move = [CABasicAnimation animationWithKeyPath:@"position"];
        move.fromValue = [NSValue valueWithCGPoint:startPt];
        move.toValue = [NSValue valueWithCGPoint:CGPointMake(startPt.x + dx, startPt.y + dy)];

        CAKeyframeAnimation *fade = [CAKeyframeAnimation animationWithKeyPath:@"opacity"];
        fade.values = @[@0.0, @0.95, @0.85, @0.0];
        fade.keyTimes = @[@0.0, @0.18, @0.65, @1.0];

        CABasicAnimation *scale = [CABasicAnimation animationWithKeyPath:@"transform.scale"];
        scale.fromValue = @0.5;
        scale.toValue = @1.05;

        CAAnimationGroup *group = [CAAnimationGroup animation];
        group.animations = @[move, fade, scale];
        group.duration = duration;
        group.beginTime = CACurrentMediaTime() + delay;
        group.fillMode = kCAFillModeBoth;
        group.removedOnCompletion = NO;
        group.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];

        [p.layer addAnimation:group forKey:@"hagemiFX"];
        [self performSelector:@selector(removeParticleView:) withObject:p afterDelay:(delay + duration + 0.08)];
    }
}

@end
