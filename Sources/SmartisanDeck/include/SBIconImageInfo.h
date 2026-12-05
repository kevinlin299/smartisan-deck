#import <UIKit/UIKit.h>

// SpringBoard 的图标几何结构体。Swift 的 @convention(block) 不能返回自定义
// Swift struct（不可导出到 ObjC），所以它在 ObjC 侧定义，Swift 通过桥接头
// 使用。字段顺序按 iOS 15 的布局：size、scale、continuousCornerRadius。
typedef struct {
    CGSize size;
    CGFloat scale;
    CGFloat continuousCornerRadius;
} SBIconImageInfo;
