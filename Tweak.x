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

// Deslizar hacia abajo sobre una tarjeta pone o quita el candado
@interface CTGesto : NSObject <UIGestureRecognizerDelegate>
+ (instancetype)compartido;
- (void)deslizar:(UIPanGestureRecognizer *)g;
@end

@implementation CTGesto
+ (instancetype)compartido {
    static CTGesto *c;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ c = [CTGesto new]; });
    return c;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)g {
    CGPoint v = [(UIPanGestureRecognizer *)g velocityInView:g.view.window];
    return v.y > 0 && v.y > fabs(v.x) * 1.5;
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)a shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)b {
    return YES;
}
- (void)deslizar:(UIPanGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateEnded) return;
    if ([g translationInView:g.view.window].y < 50) return;
    SBFluidSwitcherItemContainer *c = (SBFluidSwitcherItemContainer *)g.view;
    AlternarCandado(c.appLayout);
    if ([c respondsToSelector:@selector(setKillable:)]) [c setKillable:!Bloqueada(c.appLayout)];
    [c ct_refrescar];
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
}
@end

%hook SBFluidSwitcherItemContainer

- (void)layoutSubviews {
    %orig;
    [self ct_refrescar];
}

- (void)setKillable:(BOOL)killable {
    %orig(killable && !Bloqueada(self.appLayout));
}

- (BOOL)isKillable {
    if (Bloqueada(self.appLayout)) return NO;
    return %orig;
}

%new
- (void)ct_refrescar {
    if (!objc_getAssociatedObject(self, &kGesto)) {
        UIPanGestureRecognizer *g = [[UIPanGestureRecognizer alloc] initWithTarget:[CTGesto compartido] action:@selector(deslizar:)];
        g.delegate = [CTGesto compartido];
        g.cancelsTouchesInView = NO;
        [self addGestureRecognizer:g];
        objc_setAssociatedObject(self, &kGesto, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    UIImageView *candado = objc_getAssociatedObject(self, &kCandado);
    if (!Bloqueada(self.appLayout)) {
        candado.hidden = YES;
        return;
    }
    if (!candado) {
        candado = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"lock.circle.fill"]];
        candado.tintColor = [UIColor whiteColor];
        candado.backgroundColor = [UIColor colorWithWhite:0 alpha:0.7];
        candado.clipsToBounds = YES;
        objc_setAssociatedObject(self, &kCandado, candado, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [self addSubview:candado];
    }
    // La tarjeta esta encogida: agrandamos el candado para que se vea siempre igual
    CGFloat ancho = self.bounds.size.width;
    if (ancho <= 0) return;
    CGFloat escala = [self convertRect:self.bounds toView:nil].size.width / ancho;
    // Si la tarjeta ocupa casi toda la pantalla es la app abierta: sin candado
    CGFloat enPantalla = [self convertRect:self.bounds toView:nil].size.width;
    if (!self.window || escala <= 0.05 || enPantalla > [UIScreen mainScreen].bounds.size.width * 0.75) {
        candado.hidden = YES;
        return;
    }
    CGFloat lado = 28 / escala, margen = 6 / escala;
    candado.frame = CGRectMake(ancho - lado - margen, margen, lado, lado);
    candado.layer.cornerRadius = lado / 2;
    candado.hidden = NO;
    [self bringSubviewToFront:candado];
}

%end

#pragma mark - Boton

%hook SBFluidSwitcherViewController

- (void)viewDidLoad {
    %orig;
    __weak SBFluidSwitcherViewController *yo = self;
    NSTimer *t = [NSTimer timerWithTimeInterval:0.15 repeats:YES block:^(NSTimer *timer) {
        if (!yo) { [timer invalidate]; return; }
        [yo ct_actualizarBoton];
    }];
    [[NSRunLoop mainRunLoop] addTimer:t forMode:NSRunLoopCommonModes];
    objc_setAssociatedObject(self, &kTimer, t, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%new
- (void)ct_actualizarBoton {
    UIButton *boton = objc_getAssociatedObject(self, &kBoton);
    UIView *vista = self.viewIfLoaded;
    // Revisar los candados tambien al abrir o cerrar una app
    for (id layout in [self appLayouts]) {
        SBFluidSwitcherItemContainer *t = [self _itemContainerForAppLayoutIfExists:layout];
        [t ct_refrescar];
    }
    if (!vista.window || vista.window.hidden) { boton.hidden = YES; return; }

    CGRect pantalla = vista.bounds;
    CGFloat abajo = 0, anchoTarjeta = 0;
    NSInteger visibles = 0;
    BOOL appAbierta = NO;
    for (id layout in [self appLayouts]) {
        UIView *c = [self _itemContainerForAppLayoutIfExists:layout];
        if (!c.window || c.hidden || c.alpha < 0.1) continue;
        CGRect r = [c convertRect:c.bounds toView:vista];
        if (!CGRectIntersectsRect(r, pantalla)) continue;
        if (r.size.width > pantalla.size.width * 0.75) { appAbierta = YES; break; }
        visibles++;
        abajo = MAX(abajo, CGRectGetMaxY(r));
        anchoTarjeta = MAX(anchoTarjeta, r.size.width);
    }
    if (appAbierta || visibles == 0) { boton.hidden = YES; return; }

    if (!boton) {
        boton = [UIButton buttonWithType:UIButtonTypeSystem];
        boton.tintColor = [UIColor whiteColor];
        boton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.55];
        [boton addTarget:self action:@selector(ct_pulsado) forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(self, &kBoton, boton, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [vista addSubview:boton];
    }

    // Tamano segun el hueco que dejan las tarjetas
    CGFloat limite = pantalla.size.height - MAX(vista.window.safeAreaInsets.bottom * 0.5, 8);
    CGFloat hueco = limite - abajo;
    CGRect f;
    if (hueco >= 34) {
        CGFloat alto = MIN(hueco - 8, 46);
        CGFloat ancho = MAX(140, MIN(anchoTarjeta * 1.1, 220));
        f = CGRectMake((pantalla.size.width - ancho) / 2, abajo + (hueco - alto) / 2, ancho, alto);
        [boton setImage:nil forState:UIControlStateNormal];
        [boton setTitle:@"Cerrar todo" forState:UIControlStateNormal];
        boton.titleLabel.font = [UIFont boldSystemFontOfSize:MAX(13, alto * 0.38)];
    } else {
        // Sin hueco: boton redondo pequeno en la esquina
        f = CGRectMake(pantalla.size.width - 48, limite - 40, 40, 40);
        [boton setTitle:nil forState:UIControlStateNormal];
        [boton setImage:[UIImage systemImageNamed:@"xmark"] forState:UIControlStateNormal];
    }
    boton.frame = f;
    boton.layer.cornerRadius = f.size.height / 2;
    boton.hidden = NO;
    [vista bringSubviewToFront:boton];
}

%new
- (void)ct_pulsado {
    // Vibracion intermedia al pulsar (0.4 = mas suave, 1.0 = mas fuerte)
    UIImpactFeedbackGenerator *vibracion = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [vibracion impactOccurredWithIntensity:0.7];
    [self ct_cerrarRonda:0];
}

// Las tarjetas fuera de pantalla no existen todavia, por eso se repite
%new
- (void)ct_cerrarRonda:(NSInteger)ronda {
    NSInteger cerradas = 0;
    NSMutableArray *sinTarjeta = [NSMutableArray array];
    for (id layout in [[self appLayouts] copy]) {
        if (Bloqueada(layout)) continue;
        SBFluidSwitcherItemContainer *c = [self _itemContainerForAppLayoutIfExists:layout];
        if (!c) { [sinTarjeta addObject:layout]; continue; }
        // Respeta tambien candados puestos por otros tweaks
        if ([c respondsToSelector:@selector(isKillable)] && ![c isKillable]) continue;
        [self killContainer:c forReason:0];
        cerradas++;
    }

    if (cerradas > 0 && ronda < 15) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self ct_cerrarRonda:ronda + 1];
        });
        return;
    }

    // Ultimo intento para las que nunca llegaron a tener tarjeta
    Class cls = %c(SBMainSwitcherControllerCoordinator) ?: %c(SBMainSwitcherViewController);
    if (![cls respondsToSelector:@selector(sharedInstance)]) return;
    id principal = [cls performSelector:@selector(sharedInstance)];
    SEL borrar = NSSelectorFromString(@"_deleteAppLayout:forReason:");
    if (![principal respondsToSelector:borrar]) return;
    void (*llamar)(id, SEL, id, NSInteger) = (void (*)(id, SEL, id, NSInteger))[principal methodForSelector:borrar];
    for (id layout in sinTarjeta) llamar(principal, borrar, layout, 1);
}

%end
