# Réponse à l'examinateur (refus de la 1.1, règle 5.6) — à envoyer par toi

Où : App Store Connect › PlayTendo › onglet « Distribution » › version refusée › « Répondre à l'équipe de vérification
des apps » (ou App Review dans la colonne de gauche). Copier-coller le texte anglais ci-dessous, tel quel.

Ce qu'il dit, en résumé : la 1.1 contenait encore, désactivés, des textes et du code d'une autre version (consoles et
mode turbo absents de l'App Store), et une page de la présentation pouvait encore s'afficher ; ce n'était pas fait pour
cacher quoi que ce soit, tout est maintenant retiré à la compilation et vérifié automatiquement ; le site a une page
App Store à part ; la 1.2 est envoyée avec ces corrections.

```
Hello,

Thank you for the review and for the explanation. We understand the concern and have fixed it.

What happened: PlayTendo's source code is shared with a separate, non-App Store version of the app (for computers and sideloading) that supports more systems and an optional JIT helper. In version 1.1, those features were turned off in the App Store build, but some of their code and text were still present in the binary, and one page of the first-launch introduction describing that feature could still be reached by swiping past the last page. This was a mistake in how we built the App Store version, not an attempt to hide anything from review: none of these features could be enabled in the App Store app, and the app has no remote configuration, server-side switches, hidden menus or downloaded code.

What we changed in version 1.2:
1. All code and text for the systems and features that are not part of the App Store app are now removed at compile time (PLAYTENDO_APPSTORE build setting). They are not in the binary at all.
2. Our build script now scans the final app before submission and refuses to upload it if any of these features' text, files or URL schemes remain.
3. The introduction screens and the Settings only show what the app actually does.
4. The app supports exactly these systems: NES, Super Nintendo, Nintendo 64, Game Boy, Game Boy Color, Game Boy Advance, Nintendo DS, Nintendo 3DS, PlayStation and PSP. All engines run without JIT.
5. Our support URL now points to a page dedicated to the App Store app: https://playtendo.me/app-store/
6. The included controller skins no longer show any console maker's logo; the only marking left is the system name "PSP" on the PSP skin, which identifies the supported system.

The App Review notes of version 1.2 describe how to test the app with a free homebrew game. We are happy to answer any question.

Thank you,
The PlayTendo team
```
