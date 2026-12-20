#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

void HagemiLog(NSString *format, ...) NS_FORMAT_FUNCTION(1, 2);
NSString *HagemiLogFilePath(void);

#ifdef __cplusplus
}
#endif
