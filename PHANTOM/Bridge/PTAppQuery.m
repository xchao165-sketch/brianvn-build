//
//  PTAppQuery.m
//

#import "PTAppQuery.h"
#import <objc/message.h>
#import <objc/runtime.h>
#import <sys/utsname.h>
#import <sys/sysctl.h>

static id PTCall0(id target, NSString *name) {
    SEL sel = NSSelectorFromString(name);
    if (!target || ![target respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(target, sel);
}

static id PTCall1(id target, NSString *name, id arg) {
    SEL sel = NSSelectorFromString(name);
    if (!target || ![target respondsToSelector:sel]) return nil;
    return ((id (*)(id, SEL, id))objc_msgSend)(target, sel, arg);
}

static id PTWorkspace(void) {
    Class cls = NSClassFromString(@"LSApplicationWorkspace");
    if (!cls) return nil;
    return PTCall0((id)cls, @"defaultWorkspace");
}

static NSString *PTStringFromURL(id url) {
    if (!url) return nil;
    if ([url isKindOfClass:[NSString class]]) return url;
    if ([url respondsToSelector:NSSelectorFromString(@"path")]) {
        id p = PTCall0(url, @"path");
        if ([p isKindOfClass:[NSString class]]) return p;
    }
    return nil;
}

NSDictionary<NSString *, id> *PTQueryApp(NSString *bundleID) {
    NSMutableDictionary *out = [NSMutableDictionary dictionary];
    if (!bundleID.length) {
        out[@"error"] = @"empty bundle id";
        return out;
    }
    out[@"bundleID"] = bundleID;
    out[@"installed"] = @NO;

    @try {
        id ws = PTWorkspace();
        if (!ws) {
            out[@"error"] = @"LSApplicationWorkspace unavailable";
            return out;
        }
        id proxy = PTCall1(ws, @"applicationProxyForIdentifier:", bundleID);
        if (!proxy) return out;

        out[@"installed"] = @YES;

        id v = PTCall0(proxy, @"bundleIdentifier");
        if ([v isKindOfClass:[NSString class]]) out[@"bundleIdentifier"] = v;

        v = PTCall0(proxy, @"localizedName");
        if ([v isKindOfClass:[NSString class]]) out[@"name"] = v;

        v = PTCall0(proxy, @"shortVersionString");
        if ([v isKindOfClass:[NSString class]]) out[@"version"] = v;

        v = PTCall0(proxy, @"bundleVersion");
        if ([v isKindOfClass:[NSString class]]) out[@"build"] = v;

        v = PTCall0(proxy, @"bundleURL");
        NSString *p = PTStringFromURL(v);
        if (p) out[@"bundlePath"] = p;

        v = PTCall0(proxy, @"dataContainerURL");
        p = PTStringFromURL(v);
        if (p) out[@"dataContainer"] = p;

        v = PTCall0(proxy, @"executableURL");
        p = PTStringFromURL(v);
        if (p) out[@"executable"] = p;

        // Đọc thêm Info.plist của app đích (bản quyền game đôi khi chỉ nằm ở đây).
        NSString *bp = out[@"bundlePath"];
        if (bp.length) {
            NSString *plistPath = [bp stringByAppendingPathComponent:@"Info.plist"];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:plistPath];
            if (info) {
                if (!out[@"version"] && info[@"CFBundleShortVersionString"])
                    out[@"version"] = info[@"CFBundleShortVersionString"];
                if (!out[@"build"] && info[@"CFBundleVersion"])
                    out[@"build"] = info[@"CFBundleVersion"];
                if (info[@"CFBundleIdentifier"])
                    out[@"plistBundleID"] = info[@"CFBundleIdentifier"];
            }
        }
    } @catch (NSException *ex) {
        out[@"error"] = ex.reason ?: @"exception";
    }
    return out;
}

NSArray<NSString *> *PTListUserApps(void) {
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    @try {
        id ws = PTWorkspace();
        if (!ws) return out;
        id apps = PTCall0(ws, @"allInstalledApplications");
        if (![apps isKindOfClass:[NSArray class]]) return out;
        for (id proxy in (NSArray *)apps) {
            @try {
                id bid = PTCall0(proxy, @"bundleIdentifier");
                if ([bid isKindOfClass:[NSString class]] && [(NSString *)bid length]) {
                    [out addObject:bid];
                }
            } @catch (__unused NSException *ex) { }
        }
    } @catch (__unused NSException *ex) { }
    return out;
}

NSDictionary<NSString *, NSString *> *PTDeviceFacts(void) {
    NSMutableDictionary<NSString *, NSString *> *out = [NSMutableDictionary dictionary];
    struct utsname u;
    if (uname(&u) == 0) {
        out[@"machine"] = @(u.machine);
        out[@"kernel"] = @(u.release);
    }
    NSOperatingSystemVersion v = NSProcessInfo.processInfo.operatingSystemVersion;
    out[@"os"] = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)v.majorVersion,
                  (long)v.minorVersion, (long)v.patchVersion];
    out[@"build"] = @"n/a";
    NSString *build = nil;
    @try {
        id cls = NSClassFromString(@"UIDevice");
        id dev = PTCall0(cls, @"currentDevice");
        if (dev) {
            id b = PTCall0(dev, @"systemVersion"); // fallback
            if ([b isKindOfClass:[NSString class]]) out[@"systemVersion"] = b;
            id n = PTCall0(dev, @"name");
            if ([n isKindOfClass:[NSString class]]) out[@"deviceName"] = n;
            id m = PTCall0(dev, @"model");
            if ([m isKindOfClass:[NSString class]]) out[@"model"] = m;
        }
    } @catch (__unused NSException *ex) { }
    // kern.osversion là nguồn build chính xác nhất mà không cần entitlement.
    int mib[2] = {CTL_KERN, KERN_OSVERSION};
    char buf[128] = {0};
    size_t len = sizeof(buf) - 1;
    if (sysctl(mib, 2, buf, &len, NULL, 0) == 0) build = @(buf);
    if (build.length) out[@"build"] = build;
    return out;
}
