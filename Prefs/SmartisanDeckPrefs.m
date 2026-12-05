#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// 自绘的设置界面。
//
// 之前用 PSListController + Root.plist，但那条路要有 Preferences.framework
// 的头文件、要靠 bundleForClass 找到 Root.plist，而动态创建的类两者都拿不到，
// 结果是能进页面但一片空白。这里改成普通的 UIViewController + UITableView，
// 只依赖 UIKit 和 NSUserDefaults，没有任何私有组件。
//
// 代价是外观不跟随系统设置 App 的样式，但换来的是每一环都可控。

static NSString *const kDomain = @"com.xhtx.smartisandeck";
static NSString *const kChangedNotification = @"com.xhtx.smartisandeck.changed";

typedef NS_ENUM(NSInteger, SDSection) {
    SDSectionGrid = 0,
    SDSectionIcon,
    SDSectionDock,
    SDSectionCount
};

@interface SmartisanDeckPrefsRootViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray<NSArray<NSDictionary *> *> *rows;
@end

@implementation SmartisanDeckPrefsRootViewController

- (instancetype)init {
    if ((self = [super init])) {
        self.title = @"锤子桌面";
        [self buildRows];
    }
    return self;
}

- (void)buildRows {
    // 每一行：标题、defaults key、类型、范围。
    self.rows = @[
        @[
            @{ @"title": @"列数", @"key": @"columns", @"min": @3, @"max": @6, @"step": @1 },
            @{ @"title": @"行数", @"key": @"rows", @"min": @3, @"max": @8, @"step": @1 },
        ],
        @[
            @{ @"title": @"图标缩放", @"key": @"iconScale", @"min": @0.6, @"max": @1.0, @"step": @0.02 },
            @{ @"title": @"图标圆角", @"key": @"iconCornerRadius", @"min": @0, @"max": @40, @"step": @1 },
        ],
        @[
            @{ @"title": @"启用 Dock", @"key": @"dockEnabled", @"switch": @YES },
            @{ @"title": @"Dock 高度", @"key": @"dockHeight", @"min": @60, @"max": @140, @"step": @2 },
        ],
    ];
}

- (NSUserDefaults *)defaults {
    return [[NSUserDefaults alloc] initWithSuiteName:kDomain];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.view.backgroundColor = [UIColor systemBackgroundColor];
    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.tableView registerClass:[UITableViewCell class] forCellReuseIdentifier:@"cell"];
    [self.view addSubview:self.tableView];

    self.navigationItem.rightBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                      target:self
                                                      action:@selector(done)];
}

- (void)done {
    [self dismissViewControllerAnimated:YES completion:nil];
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.rows.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.rows[section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case SDSectionGrid: return @"主屏网格";
        case SDSectionIcon: return @"图标";
        case SDSectionDock: return @"Dock";
        default: return nil;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"cell" forIndexPath:indexPath];
    NSDictionary *row = self.rows[indexPath.section][indexPath.row];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = row[@"title"];
    cell.accessoryView = [self controlForRow:row];
    return cell;
}

- (UIControl *)controlForRow:(NSDictionary *)row {
    id value = [[self defaults] objectForKey:row[@"key"]];

    if ([row[@"switch"] boolValue]) {
        UISwitch *toggle = [UISwitch new];
        toggle.on = value ? [value boolValue] : YES;
        objc_setAssociatedObject(toggle, @selector(controlForRow:), row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [toggle addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
        return toggle;
    }

    UISlider *slider = [UISlider new];
    slider.minimumValue = [row[@"min"] floatValue];
    slider.maximumValue = [row[@"max"] floatValue];
    float stored = value ? [value floatValue] : [row[@"min"] floatValue];
    slider.value = stored;
    slider.frame = CGRectMake(0, 0, 150, 30);
    // 存的是行描述，不是 key——用户调滑杆时要同时知道精度和 key。
    objc_setAssociatedObject(slider, @selector(controlForRow:), row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    return slider;
}

- (void)writeValue:(id)value forRow:(NSDictionary *)row {
    NSUserDefaults *defaults = [self defaults];
    [defaults setObject:value forKey:row[@"key"]];
    [defaults synchronize];

    // SpringBoard 那边监听这个跨进程通知。
    CFNotificationCenterPostNotification(
        CFNotificationCenterGetDarwinNotifyCenter(),
        (__bridge CFStringRef)kChangedNotification, NULL, NULL, true);
}

- (void)sliderChanged:(UISlider *)slider {
    NSDictionary *row = objc_getAssociatedObject(slider, @selector(controlForRow:));
    if (!row) return;

    // 按步长取整，避免存进 0.88000001 这种值。
    float step = [row[@"step"] floatValue];
    float snapped = roundf(slider.value / step) * step;
    slider.value = snapped;

    // 整数项（列、行、圆角、高度）存整数，小数项存浮点。
    if (step >= 1.0f) {
        [self writeValue:@((NSInteger)llroundf(snapped)) forRow:row];
    } else {
        [self writeValue:@(snapped) forRow:row];
    }
    NSLog(@"[SmartisanDeck] %@ = %@", row[@"key"], [self defaults].dictionaryRepresentation[row[@"key"]]);
}

- (void)toggleChanged:(UISwitch *)toggle {
    NSDictionary *row = objc_getAssociatedObject(toggle, @selector(controlForRow:));
    if (!row) return;
    [self writeValue:@(toggle.isOn) forRow:row];
}

@end

static UIViewController *SmartisanDeckMakeRootViewController(void) {
    SmartisanDeckPrefsRootViewController *root = [SmartisanDeckPrefsRootViewController new];
    return [[UINavigationController alloc] initWithRootViewController:root];
}

// PreferenceLoader 用 isController + detail 指定入口时，会向 bundle 里的主类
// 发 -rootListController；也有的版本直接按 detail 类名实例化。两种都满足。
@interface SmartisanDeckPrefsListController : NSObject
@end

@implementation SmartisanDeckPrefsListController
- (UIViewController *)rootListController {
    return SmartisanDeckMakeRootViewController();
}
+ (UIViewController *)rootListController {
    return SmartisanDeckMakeRootViewController();
}
@end
