#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>

// Preferences.framework 只存在于设备上，Xcode SDK 里没有，所以不能链接。
// 这里用 NSClassFromString 拿到 PSListController 并在运行时继承它。
static Class SmartisanDeckListControllerClass(void);

/// 本 bundle。
///
/// 动态创建的类没有 dyld 镜像，所以 `[NSBundle bundleForClass:]` 会回落到
/// 设置 App 自己的 bundle，PSListController 随即找不到我们的 Root.plist，
/// 面板就渲染成空白。用 dladdr 从本文件所在的可执行路径反推 bundle 目录，
/// 这是唯一不依赖类与镜像关联的办法。
static NSBundle *SmartisanDeckPrefsBundle(void) {
    static NSBundle *bundle;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Dl_info info;
        if (dladdr((const void *)SmartisanDeckPrefsBundle, &info) && info.dli_fname) {
            NSString *executable = [NSString stringWithUTF8String:info.dli_fname];
            bundle = [NSBundle bundleWithPath:[executable stringByDeletingLastPathComponent]];
        }
        if (!bundle) {
            for (NSString *path in @[
                     @"/var/jb/Library/PreferenceBundles/SmartisanDeckPrefs.bundle",
                     @"/Library/PreferenceBundles/SmartisanDeckPrefs.bundle"]) {
                if ((bundle = [NSBundle bundleWithPath:path])) break;
            }
        }
        NSLog(@"[SmartisanDeck] prefs bundle: %@", bundle.bundlePath);
    });
    return bundle;
}

static NSBundle *SmartisanDeckBundleMethod(id self, SEL _cmd) {
    return SmartisanDeckPrefsBundle();
}

static void SmartisanDeckSetValue(id self, SEL _cmd, id value, id specifier) {
    Class base = NSClassFromString(@"PSListController");
    struct objc_super sup = { self, base };
    ((void (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(&sup, _cmd, value, specifier);

    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        CFSTR("com.xhtx.smartisandeck.changed"),
        NULL, NULL, true);
}

static Class SmartisanDeckListControllerClass(void) {
    static Class cls;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class base = NSClassFromString(@"PSListController");
        if (!base) {
            NSLog(@"[SmartisanDeck] PSListController not found");
            return;
        }
        cls = objc_allocateClassPair(base, "SmartisanDeckPrefsListController", 0);
        if (!cls) return;

        class_addMethod(cls, @selector(bundle), (IMP)SmartisanDeckBundleMethod, "@@:");
        class_addMethod(cls, @selector(setPreferenceValue:specifier:),
                        (IMP)SmartisanDeckSetValue, "v@:@@");
        objc_registerClassPair(cls);
        NSLog(@"[SmartisanDeck] registered %@", NSStringFromClass(cls));
    });
    return cls;
}

__attribute__((constructor))
static void SmartisanDeckPrefsRegister(void) {
    SmartisanDeckListControllerClass();
}
