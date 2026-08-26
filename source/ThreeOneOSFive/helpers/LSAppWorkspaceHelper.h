#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

BOOL LSAppIsInstalled(NSString *bundleID);
BOOL LSAppOpen(NSString *bundleID);

NS_ASSUME_NONNULL_END