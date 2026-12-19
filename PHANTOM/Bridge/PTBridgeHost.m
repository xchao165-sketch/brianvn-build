//
//  PTBridgeHost.m
//

#import "PTBridgeHost.h"
#import "Hotd0gShim.h"

static PTLineCallback gLineCallback = NULL;

void PTSetLineCallback(PTLineCallback cb) {
    gLineCallback = cb;
}

void PTInstallHotdogLogger(void) {
    hd_set_logger(^(NSString *line) {
        if (gLineCallback && line) {
            gLineCallback(line.UTF8String);
        }
    });
}
