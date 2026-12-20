#import "HagemiChatClient.h"
#import "HagemiPrefs.h"
#import "HagemiLines.h"
#import "HagemiLog.h"

static HagemiChatClient *gSharedClient = nil;

@interface HagemiChatClient () <NSURLSessionDataDelegate>
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *history;
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) NSMutableData *receivedData;
@end

@implementation HagemiChatClient

+ (instancetype)sharedClient {
    @synchronized(self) {
        if (!gSharedClient) {
            gSharedClient = [[HagemiChatClient alloc] init];
        }
    }
    return gSharedClient;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _history = [NSMutableArray array];
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 20.0;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:[NSOperationQueue mainQueue]];
    }
    return self;
}

- (void)clearHistory {
    [self.history removeAllObjects];
}

- (void)deliverResult:(NSDictionary *)info {
    if ([self.delegate respondsToSelector:@selector(hagemiChatDidReceiveMood:reply:error:)]) {
        [self.delegate hagemiChatDidReceiveMood:info[@"mood"] reply:info[@"reply"] error:info[@"error"]];
    }
}

- (void)sendMessage:(NSString *)userText {
    if (!userText.length) return;
    HagemiPrefs *prefs = [HagemiPrefs sharedPrefs];
    NSString *apiKey = [prefs.geminiAPIKey stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];

    if (apiKey.length == 0) {
        NSString *offline = [HagemiLines randomLineForKey:@"talk_offline" language:prefs.language];
        [self performSelectorOnMainThread:@selector(deliverResult:)
                               withObject:@{ @"mood": @"thinking", @"reply": offline ?: @"" }
                            waitUntilDone:NO];
        return;
    }

    NSString *base = prefs.geminiBaseURL;
    while ([base hasSuffix:@"/"]) base = [base substringToIndex:base.length - 1];
    NSString *urlStr = [NSString stringWithFormat:@"%@/v1beta/models/%@:generateContent?key=%@",
                        base, prefs.geminiModel, apiKey];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        [self deliverResult:@{ @"mood": @"oops", @"error": @"Invalid Gemini Base URL" }];
        return;
    }

    [self.history addObject:@{ @"role": @"user", @"parts": @[@{ @"text": userText }] }];
    while (self.history.count > 20) [self.history removeObjectAtIndex:0];

    NSDictionary *payload = @{
        @"systemInstruction": @{
            @"parts": @[@{ @"text": [HagemiLines personaPromptForLanguage:prefs.language] }]
        },
        @"contents": [self.history copy],
        @"generationConfig": @{
            @"temperature": @0.85,
            @"maxOutputTokens": @160
        }
    };

    NSError *jsonErr = nil;
    NSData *body = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonErr];
    if (jsonErr || !body) {
        [self deliverResult:@{ @"mood": @"oops", @"error": @"Request encoding failed" }];
        return;
    }

    self.receivedData = [NSMutableData data];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    req.HTTPBody = body;

    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:req];
    [task resume];
}

- (void)URLSession:(NSURLSession *)session dataTask:(NSURLSessionDataTask *)dataTask didReceiveData:(NSData *)data {
    [self.receivedData appendData:data];
}

- (void)URLSession:(NSURLSession *)session task:(NSURLSessionTask *)task didCompleteWithError:(NSError *)error {
    if (error || self.receivedData.length == 0) {
        HagemiLog(@"Chat error: %@", error);
        [self deliverResult:@{ @"mood": @"oops", @"error": error.localizedDescription ?: @"Network error" }];
        return;
    }
    NSDictionary *json = [NSJSONSerialization JSONObjectWithData:self.receivedData options:0 error:nil];
    NSString *rawText = nil;
    NSArray *candidates = json[@"candidates"];
    if ([candidates isKindOfClass:[NSArray class]] && candidates.count > 0) {
        NSArray *parts = candidates[0][@"content"][@"parts"];
        if ([parts isKindOfClass:[NSArray class]] && parts.count > 0) {
            rawText = parts[0][@"text"];
        }
    }
    if (![rawText isKindOfClass:[NSString class]] || rawText.length == 0) {
        NSString *apiErr = json[@"error"][@"message"] ?: @"Empty response";
        [self deliverResult:@{ @"mood": @"oops", @"error": apiErr }];
        return;
    }

    [self.history addObject:@{ @"role": @"model", @"parts": @[@{ @"text": rawText }] }];

    NSString *trimmed = [rawText stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    NSString *mood = @"happy";
    NSString *line = trimmed;
    NSRange sep = [trimmed rangeOfString:@"|"];
    if (sep.location == NSNotFound) sep = [trimmed rangeOfString:@"｜"];
    if (sep.location != NSNotFound && sep.location < 20) {
        mood = [[trimmed substringToIndex:sep.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]].lowercaseString;
        line = [[trimmed substringFromIndex:sep.location + sep.length] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    }
    [self deliverResult:@{ @"mood": mood ?: @"happy", @"reply": line ?: @"" }];
}

@end
