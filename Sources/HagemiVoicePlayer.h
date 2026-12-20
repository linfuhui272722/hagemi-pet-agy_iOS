#import <Foundation/Foundation.h>

@interface HagemiVoicePlayer : NSObject

+ (instancetype)sharedPlayer;
- (void)playForKey:(NSString *)key;
- (void)stop;

@end
