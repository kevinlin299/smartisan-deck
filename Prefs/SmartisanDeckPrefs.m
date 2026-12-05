#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

// Preferences.framework 只存在于设备上，Xcode SDK 里没有，所以不能链接。
// 这里用 NSClassFromString 拿到 PSListController 并在运行时继承它——这也是
// 免头文件写 PreferenceBundle 的常见做法。
static Class SmartisanDeckListControllerClass(void) {
    static Class cls;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Class base = NSClassFromString(@"PSListController");
        if (!base) return;

        __block void (^setValue)(id, SEL, id, id);
        setValue = ^(id self_, SEL cmd, id value, id specifier) {
            // 调用父类实现：这里是基类的 PSListController 方法。
            struct objc_super sup = { self_, base };
            ((void (*)(struct objc_super *, SEL, id, id))objc_msgSendSuper)(
                &sup, cmd, value, specifier);

            // 跨进程通知：SpringBoard 监听并重算布局。
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                CFSTR("com.xhtx.smartisandeck.changed"),
                NULL, NULL, true);
        };

        const char *name = "SmartisanDeckPrefsListController";
        cls = objc_allocateClassPair(base, name, 0);
        if (!cls) return;
        class_addMethod(cls, @selector(setPreferenceValue:specifier:),
                        imp_implementationWithBlock(setValue), "v@:@@");
        objc_registerClassPair(cls);
    });
    return cls;
}

__attribute__((constructor))
static void SmartisanDeckPrefsRegister(void) {
    // 面板加载时把类注册好；Root.plist 的 NSPrincipalClass 指向它。
    SmartisanDeckListControllerClass();
}
