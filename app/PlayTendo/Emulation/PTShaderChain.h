#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

NS_ASSUME_NONNULL_BEGIN

/// Chaîne de shaders « slang » de RetroArch (fichier .slangp et ses passes), jouée par librashader 0.12.1
/// (libs/librashader, partie Metal seulement ; scripts/build_librashader.sh). Sert à l'écran de jeu (GameRenderer).
/// Une chaîne ne s'utilise que sur un seul fil à la fois (règle de librashader) : celui de l'écran de jeu.
@interface PTShaderChain : NSObject

/// Lit le .slangp et ses fichiers, les traduit pour Metal (≈ 0,3 s pour un shader simple) ; nil et `error` si le
/// shader est refusé (fichier manquant, passe que Metal n'accepte pas…).
- (nullable instancetype)initWithPreset:(NSString *)path
                                  queue:(id<MTLCommandQueue>)queue
                                  error:(NSError **)error NS_DESIGNATED_INITIALIZER;

/// Applique la chaîne à `input` (l'image du jeu à sa taille d'origine) et dessine le résultat sur toute la surface de
/// `output`. `commandBuffer` doit être vide (règle de librashader) ; à valider ensuite par l'appelant.
- (BOOL)renderInto:(id<MTLTexture>)output
              from:(id<MTLTexture>)input
     commandBuffer:(id<MTLCommandBuffer>)commandBuffer
        frameCount:(NSUInteger)frameCount
             error:(NSError **)error;

- (instancetype)init NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
