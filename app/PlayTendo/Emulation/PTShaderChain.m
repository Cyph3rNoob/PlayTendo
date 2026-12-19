#import "PTShaderChain.h"

#define LIBRA_RUNTIME_METAL 1
#include "librashader.h"

/// Message d'erreur de librashader (`step` : étape en cours), puis erreur libérée.
static NSError *PTShaderError(libra_error_t failure, NSString *step) {
    NSString *detail = @"?";
    char *text = NULL;
    if (libra_error_write(failure, &text) == 0 && text != NULL) {
        detail = [NSString stringWithUTF8String:text] ?: @"?";
        libra_error_free_string(&text);
    }
    libra_error_free(&failure);
    NSString *message = [NSString stringWithFormat:@"%@ : %@", step, detail];
    return [NSError errorWithDomain:@"PlayTendo.Shader" code:1 userInfo:@{NSLocalizedDescriptionKey: message}];
}

@implementation PTShaderChain {
    libra_mtl_filter_chain_t _chain;
}

- (nullable instancetype)initWithPreset:(NSString *)path
                                  queue:(id<MTLCommandQueue>)queue
                                  error:(NSError **)error {
    if (!(self = [super init])) return nil;
    libra_shader_preset_t preset = NULL;
    libra_error_t failure = libra_preset_create(path.fileSystemRepresentation, &preset);
    if (failure != NULL) {
        NSError *reason = PTShaderError(failure, @"lecture du shader");
        if (error) *error = reason;
        return nil;
    }
    filter_chain_mtl_opt_t options = { .version = LIBRASHADER_CURRENT_VERSION, .force_no_mipmaps = false };
    // La chaîne reprend toujours le preset, même en cas d'échec (il devient nul). Ne pas appeler libra_preset_free
    // ensuite : malgré sa documentation, librashader 0.12.1 s'arrête net sur un preset nul (presets.rs, unwrap).
    failure = libra_mtl_filter_chain_create(&preset, queue, &options, &_chain);
    if (failure != NULL) {
        NSError *reason = PTShaderError(failure, @"préparation pour Metal");
        if (error) *error = reason;
        return nil;
    }
    return self;
}

- (BOOL)renderInto:(id<MTLTexture>)output
              from:(id<MTLTexture>)input
     commandBuffer:(id<MTLCommandBuffer>)commandBuffer
        frameCount:(NSUInteger)frameCount
             error:(NSError **)error {
    libra_error_t failure = libra_mtl_filter_chain_frame(&_chain, commandBuffer, frameCount, input, output,
                                                         NULL, NULL, NULL);
    if (failure != NULL) {
        NSError *reason = PTShaderError(failure, @"dessin");
        if (error) *error = reason;
        return NO;
    }
    return YES;
}

- (void)dealloc {
    if (_chain != NULL) libra_mtl_filter_chain_free(&_chain);
}

@end
