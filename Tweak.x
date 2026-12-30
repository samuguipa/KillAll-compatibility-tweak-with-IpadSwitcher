#import <UIKit/UIKit.h>
#import <objc/runtime.h>

@interface SBFluidSwitcherItemContainer : UIView
@property (nonatomic, retain) id appLayout;
- (void)setKillable:(BOOL)killable;
- (BOOL)isKillable;
- (void)ct_refrescar;
@end

@interface SBFluidSwitcherViewController : UIViewController
- (NSArray *)appLayouts;
- (id)_itemContainerForAppLayoutIfExists:(id)layout;
- (void)killContainer:(id)container forReason:(NSInteger)reason;
- (void)ct_actualizarBoton;
- (void)ct_cerrarRonda:(NSInteger)ronda;
@end

static NSString *const kClave = @"CerrarTodoBloqueadas";
static char kBoton, kTimer, kCandado, kGesto;

#pragma mark - Candados

static NSArray *AppsDe(id layout) {
    NSMutableArray *ids = [NSMutableArray array];
    if (![layout respondsToSelector:@selector(allItems)]) return ids;
    for (id item in [layout valueForKey:@"allItems"]) {
        if ([item respondsToSelector:@selector(bundleIdentifier)]) {
            NSString *bid = [item valueForKey:@"bundleIdentifier"];
            if (bid) [ids addObject:bid];
        }
    }
    return ids;
}

static BOOL Bloqueada(id layout) {
    NSArray *guardadas = [[NSUserDefaults standardUserDefaults] arrayForKey:kClave];
    for (NSString *bid in AppsDe(layout))
        if ([guardadas containsObject:bid]) return YES;
    return NO;
}

static void AlternarCandado(id layout) {
    NSArray *apps = AppsDe(layout);
    if (!apps.count) return;
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSMutableArray *lista = [NSMutableArray arrayWithArray:[d arrayForKey:kClave] ?: @[]];
    if (Bloqueada(layout)) {
        [lista removeObjectsInArray:apps];
    } else {
        [lista addObjectsFromArray:apps];
    }
    [d setObject:lista forKey:kClave];
}

// Deslizar
