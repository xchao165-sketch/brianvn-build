#import "LSAppWorkspaceHelper.h"
#import <UIKit/UIKit.h>
#import <objc/message.h>

static id LSWorkspace(void) {
    Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
    if (!workspaceClass) return nil;
    SEL defaultWorkspaceSel = NSSelectorFromString(@"defaultWorkspace");
    if (![workspaceClass respondsToSelector:defaultWorkspaceSel]) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(workspaceClass, defaultWorkspaceSel);
}

BOOL LSAppIsInstalled(NSString *bundleID) {
    if (bundleID.length == 0) return NO;
    id workspace = LSWorkspace();
    if (!workspace) return NO;
    SEL bidSel = NSSelectorFromString(@"bundleIdentifier");
    for (NSString *selectorName in @[@"allInstalledApplications", @"allApplications"]) {
        SEL allAppsSel = NSSelectorFromString(selectorName);
        if (![workspace respondsToSelector:allAppsSel]) continue;
        NSArray *apps = ((id (*)(id, SEL))objc_msgSend)(workspace, allAppsSel);
        if (![apps isKindOfClass:[NSArray class]]) continue;
        for (id app in apps) {
            if (![app respondsToSelector:bidSel]) continue;
            NSString *bid = ((NSString *(*)(id, SEL))objc_msgSend)(app, bidSel);
            if ([bid isEqualToString:bundleID]) return YES;
        }
    }
    return NO;
}

BOOL LSAppOpen(NSString *bundleID) {
    if (bundleID.length == 0) return NO;
    id workspace = LSWorkspace();
    if (!workspace) return NO;
    SEL openSel = NSSelectorFromString(@"openApplicationWithBundleID:");
    if (![workspace respondsToSelector:openSel]) return NO;
    return ((BOOL (*)(id, SEL, NSString *))objc_msgSend)(workspace, openSel, bundleID);
}