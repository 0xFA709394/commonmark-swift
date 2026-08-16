#import "ObjcExampleViewController.h"
// CocoaPods 将所有 subspec 编译进单个 CommonMark 动态框架,
// 生成的 Swift 兼容头随框架安装,直接以 <模块/头> 形式引用。
#import <CommonMark/CommonMark-Swift.h>

@implementation ObjcExampleViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"OC 调用示例";
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    
    MarkdownView *markdownView = [[MarkdownView alloc] initWithFrame:self.view.bounds];
    markdownView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    
    MarkdownStyle *style = MarkdownStyle.defaultStyle;
    style.paragraphSpacing = 12;
    markdownView.style = style;
    
    markdownView.markdown = @"# Objective-C\n\n"
    @"由 **ObjcExampleViewController.m** 创建并渲染。\n\n"
    @"- [x] OC 设置 markdown\n"
    @"- [x] OC 调整 style\n\n"
    @"[链接](https://example.com)";
    
    [self.view addSubview:markdownView];
}

@end
