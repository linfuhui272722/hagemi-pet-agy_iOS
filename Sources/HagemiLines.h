#import <Foundation/Foundation.h>

@interface HagemiLines : NSObject

+ (NSString *)randomLineForKey:(NSString *)key language:(NSString *)language;
+ (nullable NSString *)consumeLastKey;
+ (NSString *)greetingKeyForCurrentTime;
+ (nullable NSString *)festivalKeyForCurrentDate;
+ (NSString *)personaPromptForLanguage:(NSString *)language;
+ (NSString *)poseForMood:(NSString *)mood;

@end
