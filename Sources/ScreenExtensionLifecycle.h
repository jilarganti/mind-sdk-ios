#ifndef ScreenExtensionLifecycle_h
#define ScreenExtensionLifecycle_h

#import <Foundation/Foundation.h>
#import <ReplayKit/ReplayKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface ScreenExtensionLifecycle : NSObject
+ (void)finishBroadcastGracefully:(RPBroadcastSampleHandler *)sampleHandler;
@end

NS_ASSUME_NONNULL_END

#endif /* ScreenExtensionLifecycle_h */
