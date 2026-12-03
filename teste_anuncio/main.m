// App minimo para comparar o intersticial de TESTE do Google: tela UIKit comum x laco do quadro no estilo do SDL.
#import <GoogleMobileAds/GoogleMobileAds.h>
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>

static NSString* Arg(NSString* nome, NSString* padrao) {
    for (NSString* a in NSProcessInfo.processInfo.arguments)
        if ([a hasPrefix:[nome stringByAppendingString:@"="]]) return [a substringFromIndex:nome.length + 1];
    return padrao;
}

// Trava do intersticial do Cherry (FecharAnuncioDD.mm, o MESMO arquivo do jogo): aqui ficam as duas funcoes da
// Unity que ela usa. Modo vigia=N: o app nao fecha nada; quem derruba o anuncio aos N s e a trava.
void DD_VigiarAnuncio(float limiteS, const char* objeto, const char* metodo);
void DD_PararDeVigiarAnuncio(void);
static UIViewController* gTela;
UIViewController* UnityGetGLViewController(void) { return gTela; }

@interface Tela : UIViewController <GADFullScreenContentDelegate>
@property(strong) GADInterstitialAd* anuncio;
@property int vez;
@end
void UnitySendMessage(const char* obj, const char* method, const char* msg) {
    Tela* t = (Tela*)gTela;
    NSLog(@"[ab] vez %d TRAVA avisou %s.%s(%s) por cima agora: %@", t.vez, obj, method, msg, t.presentedViewController ? NSStringFromClass(t.presentedViewController.class) : @"NADA");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        NSLog(@"[ab] vez %d 4 s depois da trava, por cima: %@", t.vez, t.presentedViewController ? NSStringFromClass(t.presentedViewController.class) : @"NADA");
        [t performSelector:@selector(carrega)];
    });
}
@implementation Tela
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return [Arg(@"giro", @"deitado") isEqual:@"retrato"] ? UIInterfaceOrientationMaskPortrait : UIInterfaceOrientationMaskLandscape;
}
- (BOOL)prefersStatusBarHidden { return YES; }
- (void)viewDidLoad { [super viewDidLoad]; self.view.backgroundColor = UIColor.greenColor; }
- (void)carrega {
    self.vez++;
    if (self.vez > [Arg(@"vezes", @"6") intValue]) { NSLog(@"[ab] FIM"); exit(0); }
    [GADInterstitialAd loadWithAdUnitID:Arg(@"id", @"ca-app-pub-3940256099942544/4411468910") request:[GADRequest request]
                      completionHandler:^(GADInterstitialAd* a, NSError* e) {
        if (e) { NSLog(@"[ab] vez %d falhou %@", self.vez, e.localizedDescription);
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self carrega]; }); return; }
        self.anuncio = a; a.fullScreenContentDelegate = self;
        NSLog(@"[ab] vez %d carregou %@", self.vez, [a.responseInfo.dictionaryRepresentation description]);
        int vigia = [Arg(@"vigia", @"0") intValue];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            NSLog(@"[ab] vez %d mostra", self.vez);
            if (vigia > 0) DD_VigiarAnuncio(vigia, "Anuncios", "AoEstourarLimiteDoAnuncio");
            [a presentFromRootViewController:self];
        });
        for (int s = 4; s <= 10; s += 3)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (2 + s) * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ [self olha:s]; });
        if (vigia > 0) return;   // ninguem fecha: so a trava
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 14 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            NSLog(@"[ab] vez %d fecha", self.vez);
            if (self.presentedViewController) [self dismissViewControllerAnimated:NO completion:^{ [self carrega]; }]; else [self carrega];
        });
    }];
}
- (void)junta:(UIView*)v nivel:(int)n em:(NSMutableString*)t {
    if (n > 14) return;
    [t appendFormat:@"%*s%@ %@%s alfa %.1f\n", n, "", NSStringFromClass(v.class), NSStringFromCGRect(v.frame), v.hidden ? " ESCONDIDA" : "", v.alpha];
    if ([v isKindOfClass:WKWebView.class]) {
        int vez = self.vez;
        [(WKWebView*)v evaluateJavaScript:@"JSON.stringify({url:location.href.slice(0,120),w:innerWidth,h:innerHeight,tam:document.documentElement.outerHTML.length,txt:document.body?document.body.innerText.slice(0,200):'',videos:[].map.call(document.querySelectorAll('video'),function(v){return [v.src.slice(0,120),v.readyState,v.paused,v.currentTime,v.videoWidth,v.error?v.error.code:0,v.clientWidth,v.clientHeight]}),imgs:document.images.length,ifr:[].map.call(document.querySelectorAll('iframe'),function(f){return [f.clientWidth,f.clientHeight,(f.src||'').slice(0,80)]}),vis:document.visibilityState})"
                        completionHandler:^(id r, NSError* e) { NSLog(@"[ab] vez %d web %@ %@", vez, r, e ? e.localizedDescription : @""); }];
        return;
    }
    for (UIView* f in v.subviews) [self junta:f nivel:n + 1 em:t];
}
- (void)olha:(int)s {
    NSMutableString* t = [NSMutableString string];
    UIViewController* p = self.presentedViewController;
    if (p) [self junta:p.view nivel:0 em:t];
    NSLog(@"[ab] vez %d aos %d s: %@ tela %@\n%@", self.vez, s, p ? NSStringFromClass(p.class) : @"NADA", NSStringFromCGRect(UIScreen.mainScreen.bounds), s == 7 ? t : @"");
}
- (void)adDidDismissFullScreenContent:(id)a { NSLog(@"[ab] vez %d saiu (aviso do SDK)", self.vez); }
- (void)adWillPresentFullScreenContent:(id)a { NSLog(@"[ab] vez %d abriu (aviso do SDK)", self.vez); }
- (void)ad:(id)a didFailToPresentFullScreenContentWithError:(NSError*)e { NSLog(@"[ab] vez %d nao apareceu %@", self.vez, e.localizedDescription); }
@end

@interface App : UIResponder <UIApplicationDelegate>
@property(strong) UIWindow* window;
@end
@implementation App
- (BOOL)application:(UIApplication*)a didFinishLaunchingWithOptions:(NSDictionary*)o {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    Tela* t = [Tela new];
    gTela = t;
    self.window.rootViewController = t;
    [self.window makeKeyAndVisible];
    if ([Arg(@"som", @"app") isEqual:@"app"]) GADMobileAds.sharedInstance.audioVideoManager.audioSessionIsApplicationManaged = YES;
    [GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus* s) { NSLog(@"[ab] ligado"); [t carrega]; }];
    if ([Arg(@"laco", @"nao") isEqual:@"sim"]) [self performSelector:@selector(laco) withObject:nil afterDelay:0];
    return YES;
}
// como o laco do SDL: nunca volta; o laco do iOS so anda dentro destas chamadas
- (void)laco {
    for (;;) @autoreleasepool { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false); }
}
@end
int main(int c, char** v) { @autoreleasepool { return UIApplicationMain(c, v, nil, @"App"); } }
