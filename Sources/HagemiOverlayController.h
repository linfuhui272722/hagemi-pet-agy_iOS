#import <UIKit/UIKit.h>

@interface HagemiOverlayWindow : UIWindow
@property (nonatomic, weak) UIView *petHitView;
@property (nonatomic, weak) UIView *bubbleHitView;
@property (nonatomic, weak) UIView *menuHitView;
@property (nonatomic, weak) UIView *chatHitView;
@end

@interface HagemiOverlayController : UIViewController

+ (instancetype)sharedController;
- (void)installOnActiveScene;
- (void)reloadPreferences;
- (void)setLockScreenActive:(BOOL)locked;

@end
