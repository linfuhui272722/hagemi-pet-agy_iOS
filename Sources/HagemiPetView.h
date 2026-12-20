#import <UIKit/UIKit.h>
#import "HagemiFXView.h"

@interface HagemiPetView : UIView

@property (nonatomic, copy, readonly) NSString *currentState;
@property (nonatomic, assign) CGFloat dragVelocityX;
@property (nonatomic, assign) BOOL isDocked;
@property (nonatomic, copy, nullable) NSString *dockSide; // @"left" or @"right"
@property (nonatomic, assign) BOOL facingLeft;
@property (nonatomic, assign) BOOL isFainted;

- (void)startAnimating;
- (void)stopAnimating;
- (void)setBaseState:(NSString *)state;
- (void)overrideState:(NSString *)state duration:(NSTimeInterval)duration;
- (void)playGesture:(NSString *)gestureName; // @"hop", @"bounce", @"squish", @"shiver", @"spin"
- (void)burstFX:(HagemiFXType)type count:(NSInteger)count;
- (void)refreshOutfitAndSize;

@end
