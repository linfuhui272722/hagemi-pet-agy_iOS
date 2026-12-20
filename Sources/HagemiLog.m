#import "HagemiLog.h"
#include <stdio.h>
#include <time.h>
#include <sys/stat.h>

NSString *HagemiLogFilePath(void) {
    return @"/var/mobile/Library/Caches/hagemipet.log";
}

void HagemiLog(NSString *format, ...) {
    if (!format) return;
    va_list args;
    va_start(args, format);
    NSString *msg = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);

    const char *paths[2] = {
        "/var/mobile/Library/Caches/hagemipet.log",
        "/tmp/hagemipet.log"
    };

    time_t now = time(NULL);
    struct tm tmNow;
    localtime_r(&now, &tmNow);
    char ts[32];
    strftime(ts, sizeof(ts), "%Y-%m-%d %H:%M:%S", &tmNow);

    const char *cmsg = [msg UTF8String] ?: "";
    for (int i = 0; i < 2; i++) {
        struct stat st;
        const char *mode = "a";
        if (stat(paths[i], &st) == 0 && st.st_size > 512 * 1024) {
            mode = "w";
        }
        FILE *fp = fopen(paths[i], mode);
        if (fp) {
            fprintf(fp, "[%s] %s\n", ts, cmsg);
            fflush(fp);
            fclose(fp);
            break;
        }
    }
}
