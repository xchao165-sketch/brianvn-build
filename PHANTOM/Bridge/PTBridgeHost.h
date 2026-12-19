//
//  PTBridgeHost.h
//  Cầu nối nhỏ để nhận log nội bộ của vendor qua callback C (an toàn kiểu).
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (*PTLineCallback)(const char *utf8);

void PTSetLineCallback(PTLineCallback cb);
void PTInstallHotdogLogger(void);

NS_ASSUME_NONNULL_END
