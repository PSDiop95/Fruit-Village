// Module iPhone / iPad de Fruit Village. Compilé par tools/ios/build_ios.sh,
// sans les en-têtes de Godot (API publiques d'Apple seulement).
//
// 1. Partage : feuille de partage du système avec l'image et le texte. Le jeu
//    dépose request.json {"path", "text"} dans le dossier donné par la variable
//    d'environnement fruit_share_ios_outbox (voir scripts/platform/share_service.gd).
// 2. Fermeture : Godot 4.7 démonte tout le moteur (Main::cleanup) dans
//    applicationWillTerminate, pendant qu'iOS arrête l'app : plantage quand le
//    joueur ferme le jeu. La sauvegarde est déjà écrite (mise en arrière-plan),
//    on quitte donc sans ce démontage.
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#include <fcntl.h>
#include <stdlib.h>
#include <unistd.h>

static NSString *outbox = nil;
static dispatch_source_t watcher = nil;

static UIViewController *top_controller() {
	UIWindow *window = nil;
	for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
		if (![scene isKindOfClass:UIWindowScene.class]) {
			continue;
		}
		for (UIWindow *w in ((UIWindowScene *)scene).windows) {
			if (w.isKeyWindow || window == nil) {
				window = w;
			}
		}
	}
	UIViewController *vc = window.rootViewController;
	while (vc.presentedViewController != nil) {
		vc = vc.presentedViewController;
	}
	return vc;
}

static void present_request() {
	NSString *request = [outbox stringByAppendingPathComponent:@"request.json"];
	NSData *data = [NSData dataWithContentsOfFile:request];
	if (data == nil) {
		return;
	}
	[NSFileManager.defaultManager removeItemAtPath:request error:nil];
	NSDictionary *d = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
	if (![d isKindOfClass:NSDictionary.class]) {
		return;
	}
	NSString *path = d[@"path"];
	NSString *text = d[@"text"];
	NSMutableArray *items = [NSMutableArray array];
	if ([path isKindOfClass:NSString.class] && [NSFileManager.defaultManager fileExistsAtPath:path]) {
		[items addObject:[NSURL fileURLWithPath:path]];
	}
	if ([text isKindOfClass:NSString.class] && text.length > 0) {
		[items addObject:text];
	}
	UIViewController *host = top_controller();
	if (items.count == 0 || host == nil || [host isKindOfClass:UIActivityViewController.class]) {
		return;
	}
	UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:items
																	   applicationActivities:nil];
	// iPad : la feuille est une bulle, elle exige un point d'ancrage.
	UIPopoverPresentationController *pop = sheet.popoverPresentationController;
	pop.sourceView = host.view;
	pop.sourceRect = CGRectMake(CGRectGetMidX(host.view.bounds), CGRectGetMidY(host.view.bounds), 1, 1);
	pop.permittedArrowDirections = 0;
	[host presentViewController:sheet animated:YES completion:nil];
}

static void watch_outbox() {
	outbox = [NSTemporaryDirectory() stringByAppendingPathComponent:@"fruit_share"];
	NSFileManager *fm = NSFileManager.defaultManager;
	[fm removeItemAtPath:outbox error:nil];
	if (![fm createDirectoryAtPath:outbox withIntermediateDirectories:YES attributes:nil error:nil]) {
		return;
	}
	int fd = open(outbox.fileSystemRepresentation, O_EVTONLY);
	if (fd < 0) {
		return;
	}
	watcher = dispatch_source_create(DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)fd, DISPATCH_VNODE_WRITE,
			dispatch_get_main_queue());
	dispatch_source_set_event_handler(watcher, ^{
		present_request();
	});
	dispatch_resume(watcher);
	setenv("fruit_share_ios_outbox", outbox.fileSystemRepresentation, 1);
}

static void quit_without_teardown() {
	Method m = class_getInstanceMethod(NSClassFromString(@"GDTAppDelegateService"),
			@selector(applicationWillTerminate:));
	if (m == nil) {
		NSLog(@"FruitShareIOS : applicationWillTerminate introuvable");
		return;
	}
	method_setImplementation(m, imp_implementationWithBlock(^(id, UIApplication *) {
		_exit(0);
	}));
}

void fruit_share_ios_init() {
	quit_without_teardown();
	watch_outbox();
}

void fruit_share_ios_deinit() {
}
