#import "ScreenExtensionLifecycle.h"

@implementation ScreenExtensionLifecycle

+ (void)finishBroadcastGracefully:(RPBroadcastSampleHandler *)sampleHandler {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wnonnull"
    [sampleHandler finishBroadcastWithError:nil];
#pragma clang diagnostic pop
}

@end
