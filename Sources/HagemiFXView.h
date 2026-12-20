#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, HagemiFXType) {
    HagemiFXTypeHearts,
    HagemiFXTypeSparkles,
    HagemiFXTypeNotes,
    HagemiFXTypeStars,
    HagemiFXTypeAnger,
    HagemiFXTypeSleepZ
};

@interface HagemiFXView : UIView

- (void)burst:(HagemiFXType)type atPoint:(CGPoint)origin count:(NSInteger)count;

@end
