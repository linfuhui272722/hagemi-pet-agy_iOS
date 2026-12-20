#import <Foundation/Foundation.h>

@protocol HagemiChatClientDelegate <NSObject>
- (void)hagemiChatDidReceiveMood:(nullable NSString *)mood
                           reply:(nullable NSString *)reply
                           error:(nullable NSString *)errorMessage;
@end

@interface HagemiChatClient : NSObject

@property (nonatomic, weak) id<HagemiChatClientDelegate> delegate;

+ (instancetype)sharedClient;
- (void)sendMessage:(NSString *)userText;
- (void)clearHistory;

@end
