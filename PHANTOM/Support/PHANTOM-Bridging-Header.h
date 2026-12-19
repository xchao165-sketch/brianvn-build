//
//  PHANTOM-Bridging-Header.h
//  Lớp cầu nối Swift <-> vendor (3105 / hotd0g) + bridge riêng của PHANTOM.
//

#import <Foundation/Foundation.h>

// ---- vendor: 3105 (YangJiiii, GPL-3.0) ----
#import "Vendor/threefive/kexploit/kexploit_opa334.h"
#import "Vendor/threefive/kexploit/kutils.h"
#import "Vendor/threefive/kexploit/krw.h"
#import "Vendor/threefive/kexploit/offsets.h"
#import "Vendor/threefive/kexploit/sandbox_escape.h"
#import "Vendor/threefive/exploit/mcm_bridge.h"
#import "Vendor/threefive/exploit/bad_query.h"

// ---- vendor: hotd0g (lostfnm, GPLv3) ----
#import "Vendor/hotd0g/Hotd0gShim.h"

// ---- PHANTOM bridge ----
#import "Bridge/PTAppQuery.h"
#import "Bridge/PTStdoutCapture.h"
#import "Bridge/PTFileOps.h"
#import "Bridge/PTBridgeHost.h"
