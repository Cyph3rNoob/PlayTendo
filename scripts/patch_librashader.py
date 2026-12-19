#!/usr/bin/env python3
"""librashader 0.12.1 : retouches PlayTendo (sans effet si déjà faites).

1. Interface C sur iPhone : librashader-capi/src/ctypes.rs n'importe la chaîne Metal (`FilterChainMetal`) que sur
   macOS (`target_os = "macos"`), alors que le type qui s'en sert est prévu pour tout Apple (`target_vendor =
   "apple"`) : la compilation pour iPhone et le simulateur échouait (« cannot find type FilterChainMetal »).

Usage : python3 scripts/patch_librashader.py <sources/librashader>
"""
import pathlib
import sys

root = pathlib.Path(sys.argv[1])

ctypes = root / "librashader-capi" / "src" / "ctypes.rs"
OLD = '#[cfg(all(target_os = "macos", feature = "runtime-metal"))]\nuse librashader::runtime::mtl::FilterChain as FilterChainMetal;\n'
NEW = ('// PlayTendo (retouche 1) : aussi sur iPhone et le simulateur, comme libra_mtl_filter_chain_t.\n'
       '#[cfg(all(target_vendor = "apple", feature = "runtime-metal"))]\n'
       'use librashader::runtime::mtl::FilterChain as FilterChainMetal;\n')
text = ctypes.read_text(encoding="utf-8")
if NEW in text:
    print("librashader : retouche 1 (Metal sur iPhone) déjà faite")
elif text.count(OLD) == 1:
    ctypes.write_text(text.replace(OLD, NEW), encoding="utf-8")
    print("librashader : retouche 1 (Metal sur iPhone)")
else:
    raise SystemExit("librashader : retouche 1 impossible (librashader-capi/src/ctypes.rs a changé)")
