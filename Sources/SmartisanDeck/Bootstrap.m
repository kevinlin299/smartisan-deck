#import <Foundation/Foundation.h>

// Swift 不支持 __attribute__((constructor))，所以构造入口放在这里，
// 转发给 Swift 那边的静态方法。
@interface SmartisanBootstrap : NSObject
+ (void)start;
@end

__attribute__((constructor))
static void SmartisanDeckInit(void) {
    [SmartisanBootstrap start];
}
