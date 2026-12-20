#import "HagemiRigLoader.h"
#import "HagemiPrefs.h"
#import "HagemiLog.h"

@implementation HagemiPoseBundle
@end

static HagemiRigLoader *gSharedLoader = nil;

@interface HagemiRigLoader ()
@property (nonatomic, strong) NSDictionary *defaultRig;
@property (nonatomic, strong) NSDictionary *winterRig;
@property (nonatomic, strong) NSCache<NSString *, HagemiPoseBundle *> *cache;
@end

@implementation HagemiRigLoader

+ (instancetype)sharedLoader {
    @synchronized(self) {
        if (!gSharedLoader) {
            gSharedLoader = [[HagemiRigLoader alloc] init];
        }
    }
    return gSharedLoader;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _cache = [[NSCache alloc] init];
        _cache.countLimit = 24;
        [self loadRigMetadata];
    }
    return self;
}

- (void)loadRigMetadata {
    NSString *root = [[HagemiPrefs sharedPrefs] artRootPath];
    NSString *defPath = [root stringByAppendingPathComponent:@"rig.json"];
    NSString *winPath = [root stringByAppendingPathComponent:@"winter/rig.json"];

    NSData *defData = [NSData dataWithContentsOfFile:defPath];
    if (defData) {
        _defaultRig = [NSJSONSerialization JSONObjectWithData:defData options:0 error:nil];
    }
    NSData *winData = [NSData dataWithContentsOfFile:winPath];
    if (winData) {
        _winterRig = [NSJSONSerialization JSONObjectWithData:winData options:0 error:nil];
    }
    HagemiLog(@"RigLoader root=%@ defaultPoses=%lu winterPoses=%lu",
              root, (unsigned long)_defaultRig.count, (unsigned long)_winterRig.count);
}

- (void)clearCache {
    [self.cache removeAllObjects];
}

- (UIImage *)imageAtRelPath:(NSString *)relPath {
    NSString *full = [[[HagemiPrefs sharedPrefs] artRootPath] stringByAppendingPathComponent:relPath];
    return [UIImage imageWithContentsOfFile:full];
}

- (UIImage *)compositeBody:(UIImage *)base cut:(UIImage *)cut under:(UIImage *)under tailRect:(CGRect)rect {
    if (!base || !cut || CGRectIsEmpty(rect)) return base;
    CGSize sz = base.size;
    if (sz.width <= 1 || sz.height <= 1) return base;

    UIGraphicsBeginImageContextWithOptions(sz, NO, 1.0);
    [base drawInRect:CGRectMake(0, 0, sz.width, sz.height) blendMode:kCGBlendModeCopy alpha:1.0];
    [cut drawInRect:rect blendMode:kCGBlendModeDestinationOut alpha:1.0];
    if (under) {
        [under drawInRect:rect blendMode:kCGBlendModeNormal alpha:1.0];
    }
    UIImage *result = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return result ?: base;
}

- (nullable HagemiPoseBundle *)loadPose:(NSString *)poseName outfit:(NSString *)outfitName {
    if (!poseName.length) poseName = @"idle";
    if (!self.defaultRig && !self.winterRig) [self loadRigMetadata];

    BOOL useWinter = [outfitName isEqualToString:@"winter"] && self.winterRig[poseName] != nil;
    if (useWinter) {
        NSDictionary *entry = self.winterRig[poseName];
        if (entry[@"alias"] && [poseName hasPrefix:@"fest_"]) {
            useWinter = NO;
        }
    }

    NSString *artPrefix = @"";
    NSString *artName = poseName;
    NSDictionary *info = nil;

    if (useWinter) {
        artPrefix = @"winter/";
        NSDictionary *entry = self.winterRig[poseName];
        if ([entry[@"alias"] isKindOfClass:[NSString class]]) {
            artName = entry[@"alias"];
        }
        info = self.winterRig[artName] ?: entry;
    } else {
        info = self.defaultRig[poseName];
        if (!info) {
            artName = @"idle";
            info = self.defaultRig[@"idle"];
        }
    }

    NSString *cacheKey = [NSString stringWithFormat:@"%@:%@", useWinter ? @"winter" : @"default", artName];
    HagemiPoseBundle *cached = [self.cache objectForKey:cacheKey];
    if (cached) return cached;

    UIImage *base = [self imageAtRelPath:[NSString stringWithFormat:@"%@%@.webp", artPrefix, artName]];
    if (!base && useWinter) {
        artPrefix = @"";
        artName = poseName;
        info = self.defaultRig[artName] ?: self.defaultRig[@"idle"];
        base = [self imageAtRelPath:[NSString stringWithFormat:@"%@.webp", artName]];
    }
    if (!base) {
        HagemiLog(@"RigLoader WARN: failed to load %@%@.webp", artPrefix, artName);
        return nil;
    }

    HagemiPoseBundle *bundle = [[HagemiPoseBundle alloc] init];
    bundle.poseName = artName;
    bundle.outfitName = useWinter ? @"winter" : @"default";

    NSArray *sizeArr = info[@"size"];
    CGSize srcSize = (sizeArr.count == 2)
        ? CGSizeMake([sizeArr[0] doubleValue], [sizeArr[1] doubleValue])
        : base.size;
    bundle.sourceSize = srcSize;

    NSArray *eyes = info[@"eyes"];
    if (eyes.count == 2 && [eyes[0] count] == 2 && [eyes[1] count] == 2) {
        bundle.eyeCenterX = ([eyes[0][0] doubleValue] + [eyes[1][0] doubleValue]) * 0.5;
    } else {
        bundle.eyeCenterX = srcSize.width * 0.5;
    }

    NSArray *tailRectArr = info[@"tailRect"];
    if (tailRectArr.count == 4) {
        CGRect tRect = CGRectMake([tailRectArr[0] doubleValue],
                                  [tailRectArr[1] doubleValue],
                                  [tailRectArr[2] doubleValue],
                                  [tailRectArr[3] doubleValue]);
        UIImage *cutImg = [self imageAtRelPath:[NSString stringWithFormat:@"%@cut/%@.webp", artPrefix, artName]];
        UIImage *underImg = [self imageAtRelPath:[NSString stringWithFormat:@"%@under/%@.webp", artPrefix, artName]];
        UIImage *tailImg = [self imageAtRelPath:[NSString stringWithFormat:@"%@tail/%@.webp", artPrefix, artName]];

        if (cutImg && tailImg) {
            bundle.bodyImage = [self compositeBody:base cut:cutImg under:underImg tailRect:tRect];
            bundle.tailImage = tailImg;
            bundle.tailRect = tRect;
            NSArray *tailPts = info[@"tail"];
            if (tailPts.count > 0 && [tailPts[0] count] == 2) {
                bundle.tailRoot = CGPointMake([tailPts[0][0] doubleValue], [tailPts[0][1] doubleValue]);
            } else {
                bundle.tailRoot = CGPointMake(CGRectGetMidX(tRect), CGRectGetMidY(tRect));
            }
        } else {
            bundle.bodyImage = base;
        }
    } else {
        bundle.bodyImage = base;
    }

    NSArray *blinkArr = info[@"blink"];
    if (blinkArr.count == 2) {
        UIImage *blinkImg = [self imageAtRelPath:[NSString stringWithFormat:@"%@blink/%@.webp", artPrefix, artName]];
        if (blinkImg) {
            bundle.blinkImage = blinkImg;
            bundle.blinkOrigin = CGPointMake([blinkArr[0] doubleValue], [blinkArr[1] doubleValue]);
        }
    }

    [self.cache setObject:bundle forKey:cacheKey];
    return bundle;
}

@end
