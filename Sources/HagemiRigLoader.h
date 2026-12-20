#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

@interface HagemiPoseBundle : NSObject

@property (nonatomic, copy) NSString *poseName;
@property (nonatomic, copy) NSString *outfitName;
@property (nonatomic, assign) CGSize sourceSize;       // e.g. 500x640
@property (nonatomic, assign) CGFloat eyeCenterX;      // for stage alignment
@property (nonatomic, strong) UIImage *bodyImage;      // full sprite OR tail-cut + under composited
@property (nonatomic, strong, nullable) UIImage *tailImage;
@property (nonatomic, assign) CGRect tailRect;         // in sourceSize coordinates
@property (nonatomic, assign) CGPoint tailRoot;        // in sourceSize coordinates
@property (nonatomic, strong, nullable) UIImage *blinkImage;
@property (nonatomic, assign) CGPoint blinkOrigin;     // in sourceSize coordinates

@end

@interface HagemiRigLoader : NSObject

+ (instancetype)sharedLoader;
- (nullable HagemiPoseBundle *)loadPose:(NSString *)poseName outfit:(NSString *)outfitName;
- (void)clearCache;

@end
