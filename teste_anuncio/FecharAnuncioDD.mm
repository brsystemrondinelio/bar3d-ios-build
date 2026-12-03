// Trava do intersticial (pedido do dono, 03/12/2026): nenhum anuncio pode prender o jogador.
//
// O SDK do AdMob nao tem comando para o app fechar um intersticial: quem mostra o X e o proprio anuncio. As vezes
// chega um anuncio quebrado, que nunca mostra o X, e o jogador so sai fechando o app. Aqui fica um relogio: o jogo
// avisa quando abre o intersticial (DD_VigiarAnuncio) e quando ele fecha sozinho (DD_PararDeVigiarAnuncio). Se o
// limite estourar com o anuncio ainda na tela, este arquivo derruba a tela do anuncio e avisa o jogo, que segue.
//
// O relogio conta so o tempo com o app ATIVO na tela: se o jogador tocou no anuncio e foi para a loja, o tempo fora
// nao conta. O relogio e do iOS (NSTimer), nao da Unity, para funcionar mesmo que a Unity esteja parada.
//
// A resposta volta para o C# por UnitySendMessage com um destes textos:
//   "fechou:<classe da tela derrubada>"   havia uma tela por cima do jogo e ela foi derrubada
//   "nada"                                nao havia tela nenhuma por cima (o anuncio nem chegou a abrir)
//
// O mesmo arquivo e compilado no app minimo de prova (repo bar3d-ios-build, teste_anuncio), que fornece as duas
// funcoes da Unity usadas aqui.

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

extern "C" UIViewController* UnityGetGLViewController(void);
extern "C" void UnitySendMessage(const char* obj, const char* method, const char* msg);

static const double PASSO_S = 0.5;

static NSTimer* gRelogio = nil;
static double gAtivoS = 0;
static double gLimiteS = 0;
static NSString* gObjeto = nil;
static NSString* gMetodo = nil;

static NSString* DerrubarTelaDoAnuncio(void)
{
    UIViewController* raiz = UnityGetGLViewController();
    UIViewController* porCima = raiz != nil ? raiz.presentedViewController : nil;
    if (porCima == nil) return @"nada";
    NSString* classe = NSStringFromClass([porCima class]);
    // Derruba tudo o que esta por cima do jogo (o anuncio e o que ele mesmo tiver aberto por cima dele).
    [raiz dismissViewControllerAnimated:NO completion:nil];
    return [@"fechou:" stringByAppendingString:classe];
}

static void Parar(void)
{
    if (gRelogio != nil) { [gRelogio invalidate]; gRelogio = nil; }
}

static void Passo(void)
{
    // Fora da tela (loja, outro app, central de controle): o tempo nao conta.
    if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) return;
    gAtivoS += PASSO_S;
    if (gAtivoS < gLimiteS) return;
    Parar();
    NSString* resultado = DerrubarTelaDoAnuncio();
    NSLog(@"[trava do anuncio] limite de %.0f s estourou: %@", gLimiteS, resultado);
    if (gObjeto != nil && gMetodo != nil)
        UnitySendMessage([gObjeto UTF8String], [gMetodo UTF8String], [resultado UTF8String]);
}

static void NaPrincipal(void (^bloco)(void))
{
    if ([NSThread isMainThread]) bloco(); else dispatch_async(dispatch_get_main_queue(), bloco);
}

extern "C" {

// Comeca (ou recomeca do zero) a contar. limiteS = segundos de app ativo ate derrubar o anuncio.
void DD_VigiarAnuncio(float limiteS, const char* objeto, const char* metodo)
{
    NSString* obj = objeto != NULL ? [NSString stringWithUTF8String:objeto] : nil;
    NSString* met = metodo != NULL ? [NSString stringWithUTF8String:metodo] : nil;
    NaPrincipal(^{
        Parar();
        if (limiteS <= 0) return;
        gAtivoS = 0;
        gLimiteS = limiteS;
        gObjeto = obj;
        gMetodo = met;
        gRelogio = [NSTimer timerWithTimeInterval:PASSO_S repeats:YES block:^(NSTimer* t) { Passo(); }];
        // "Common": o relogio anda tambem enquanto o dedo esta arrastando alguma coisa no anuncio.
        [[NSRunLoop mainRunLoop] addTimer:gRelogio forMode:NSRunLoopCommonModes];
    });
}

// O anuncio fechou por conta propria: o relogio para e nada e derrubado.
void DD_PararDeVigiarAnuncio(void)
{
    NaPrincipal(^{ Parar(); });
}

}
