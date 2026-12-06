#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

// Preferemces.framework 只存在于设备上，Xcode SDK 里没有，所以不能链接。
// 用 -undefined,dynamic_lookup（见 Prefs/Makefile）把符号留到运行时解析，
// 同时在这里声明需要用到的最小接口。
//
// 为什么必须真的继承 PSListController：设置 App 的 PSUIPrefsListController
// 在 push 详情页前会调用 -[PSListController controllerForSpecifier:]，
// 那个方法会向目标对象发送 PS 专有方法。一个普通 UIViewController 响应不了，
// 崩溃日志里就是 -[UIResponder doesNotRecognizeSelector:]。

@interface PSSpecifier : NSObject
+ (instancetype)preferenceSpecifierNamed:(NSString *)name
                                  target:(id)target
                                     set:(SEL)set
                                     get:(SEL)get
                                  detail:(Class)detail
                                    cell:(NSInteger)cell
                                editText:(NSString *)editText;
- (void)setProperty:(id)value forKey:(NSString *)key;
- (id)propertyForKey:(NSString *)key;
@end

@interface PSListController : UIViewController {
    // 真 ivar，声明在这里是为了能直接赋值；名字和类型与 Preferences 里一致。
    NSArray *_specifiers;
}
- (NSArray *)specifiers;
- (id)readPreferenceValue:(PSSpecifier *)specifier;
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier;
@end

static NSString *const kDomain = @"com.xhtx.smartisandeck";
static NSString *const kChangedNotification = @"com.xhtx.smartisandeck.changed";

// PSCellType 的取值，见 Preferences 的头文件；写成常量以免引入它。
static const NSInteger kCellSlider = 5;
static const NSInteger kCellSwitch = 6;

@interface SmartisanDeckPrefsListController : PSListController
@end

@implementation SmartisanDeckPrefsListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        NSMutableArray *specs = [NSMutableArray array];

        [specs addObject:[self groupNamed:@"主屏网格"]];
        [specs addObject:[self sliderNamed:@"列数" key:@"columns" min:3 max:6 step:1]];
        [specs addObject:[self sliderNamed:@"行数" key:@"rows" min:3 max:8 step:1]];

        [specs addObject:[self groupNamed:@"图标"]];
        [specs addObject:[self sliderNamed:@"图标缩放" key:@"iconScale" min:0.6 max:1.0 step:0.02]];
        [specs addObject:[self sliderNamed:@"图标圆角" key:@"iconCornerRadius" min:0 max:40 step:1]];

        [specs addObject:[self groupNamed:@"Dock"]];
        [specs addObject:[self switchNamed:@"启用 Dock" key:@"dockEnabled"]];
        [specs addObject:[self sliderNamed:@"Dock 高度" key:@"dockHeight" min:60 max:140 step:2]];

        _specifiers = specs;
    }
    return _specifiers;
}

- (PSSpecifier *)groupNamed:(NSString *)name {
    PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:name
                                                       target:self
                                                          set:NULL
                                                          get:NULL
                                                       detail:Nil
                                                         cell:-1
                                                     editText:nil];
    [spec setProperty:@"PSGroupCell" forKey:@"cell"];
    return spec;
}

- (PSSpecifier *)sliderNamed:(NSString *)name
                         key:(NSString *)key
                         min:(double)min
                         max:(double)max
                        step:(double)step {
    // get:/set: 由 PSListController 转发到 self 上的同名方法；这里是动态
    // 添加的，见下方 +load 里的注入。
    PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:name
                                                       target:self
                                                          set:@selector(sd_setValue:specifier:)
                                                          get:@selector(sd_readValue:)
                                                       detail:Nil
                                                         cell:kCellSlider
                                                     editText:nil];
    [spec setProperty:key forKey:@"key"];
    [spec setProperty:kDomain forKey:@"defaults"];
    [spec setProperty:@(min) forKey:@"min"];
    [spec setProperty:@(max) forKey:@"max"];
    [spec setProperty:@(step) forKey:@"step"];
    [spec setProperty:@YES forKey:@"showValue"];
    return spec;
}

- (PSSpecifier *)switchNamed:(NSString *)name key:(NSString *)key {
    PSSpecifier *spec = [PSSpecifier preferenceSpecifierNamed:name
                                                       target:self
                                                          set:@selector(sd_setValue:specifier:)
                                                          get:@selector(sd_readValue:)
                                                       detail:Nil
                                                         cell:kCellSwitch
                                                     editText:nil];
    [spec setProperty:key forKey:@"key"];
    [spec setProperty:kDomain forKey:@"defaults"];
    return spec;
}

// PSListController 会调用 specifier 里 get:/set: 指定的两个选择器。
- (id)sd_readValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    return [[[NSUserDefaults alloc] initWithSuiteName:kDomain] objectForKey:key];
}

- (void)sd_setValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kDomain];
    [defaults setObject:value forKey:key];
    [defaults synchronize];

    // SpringBoard 监听这个跨进程通知，重算布局。
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kChangedNotification, NULL, NULL, true);

    NSLog(@"[SmartisanDeck] %@ = %@", key, value);
}

@end
