# PlayTendo — fiche App Store (à copier dans App Store Connect)

Préparée le 2026-11-15 pour la version App Store (`zsh scripts/build_appstore.sh`) : NES, SNES, N64, GB/GBC, GBA, DS,
3DS, PS1, PSP, sans turbo ; gratuite avec pubs, achat « Retirer les pubs » à 5,99 €.

Règle d'Apple à garder en tête (guideline 2.3.7) : pas de marque qui n'est pas à nous dans le **nom**, le
**sous-titre** ni les **mots-clés**. Les noms de consoles restent permis dans la **description**, pour dire ce que
l'app fait (comme Delta ou RetroArch).

---

## Informations de l'app

| Champ | Contenu |
|---|---|
| Nom (30 caractères max.) | `PlayTendo` |
| Sous-titre (30 max.) | FR : `Tes jeux rétro, une seule app` · EN : `All your retro games, one app` |
| Catégorie principale | Divertissement (Entertainment) — comme Delta ; secondaire : Jeux › Arcade |
| Identifiant (bundle ID) | `com.playtendo.app` |
| Achat intégré | `com.playtendo.app.removeads` (voir plus bas) |
| URL de confidentialité | `https://playtendo.me/confidentialite/` |
| URL d'assistance | `https://playtendo.me` |
| Copyright | `2026 PlayTendo` |

### Mots-clés (100 caractères max., séparés par des virgules, sans espace)

FR : `émulateur,rétro,jeux,manette,console,8-bit,16-bit,arcade,shaders,sauvegarde,portable,pixel,skins`

EN : `emulator,retro,shaders,games,controller,console,8-bit,16-bit,arcade,handheld,save,pixel,gaming,skins`

### Texte promotionnel (170 max., modifiable sans nouvelle version)

FR : `Une seule bibliothèque pour tes jeux rétro, avec jaquettes, sauvegardes, retour arrière et manettes. Gratuit.`

EN : `One library for your retro games, with box art, save states, rewind and controller support. Free.`

---

## Nouveautés de la version 1.2 (« Nouveautés de cette version »)

(1.1 refusée le 2026-12-17, jamais publiée : la 1.2 reprend aussi ses nouveautés — skins, PPSSPP 2.0, iPhone Duo.)

FR :
```
• Nouveau thème Liquid Glass : du verre sur un fond coloré, clair ou sombre comme ton appareil. C'est le thème de départ des nouveaux joueurs ; les autres le trouvent dans Réglages › Apparence › Thème.
• Nouvelle animation de démarrage pour Liquid Glass.
• PlayTendo parle maintenant espagnol, portugais (Brésil), allemand et italien.
• Shaders : plus de 25 effets d'écran (télé cathodique, écran de Game Boy, lissage des pixels, signal NTSC…), à choisir pour chaque console dans le menu pause › IMAGE › Filtre. Tu peux aussi ajouter tes propres shaders RetroArch dans Réglages › Shaders.
• Textures HD : ajoute des packs de textures créés par des fans pour la NES, la N64, la PSP et la 3DS, dans Réglages › Textures HD. La console est reconnue toute seule.
• Skins : 9 skins de manette inclus, et tes propres skins à importer dans Réglages › Skins, puis à choisir dans le menu pause › Skin.
• PSP : nouveau moteur PPSSPP 2.0.
• iPhone Duo : affichage adapté, plié comme déplié.
• Corrections et améliorations.
```

EN :
```
• New Liquid Glass theme: glass over a colorful background, light or dark to match your device. It's the default for new players; everyone else can pick it in Settings › Appearance › Theme.
• New startup animation for Liquid Glass.
• PlayTendo now also speaks Spanish, Portuguese (Brazil), German and Italian.
• Shaders: more than 25 screen effects (CRT TV, Game Boy screen, pixel smoothing, NTSC signal…), chosen per console in the pause menu › PICTURE › Filter. You can also add your own RetroArch shaders in Settings › Shaders.
• HD Textures: add fan-made texture packs for NES, N64, PSP and 3DS in Settings › HD Textures. The console is detected automatically.
• Skins: 9 controller skins included, and import your own in Settings › Skins, then pick one in the pause menu › Skin.
• PSP: new PPSSPP 2.0 engine.
• iPhone Duo: adapted display, folded or unfolded.
• Bug fixes and improvements.
```

---

## Description — français

```
PlayTendo réunit tes jeux rétro dans une seule bibliothèque, belle et simple.

Ajoute tes propres jeux (fichiers, .zip, .7z, .rar) : PlayTendo les reconnaît, trouve leur jaquette et les range par console. Un toucher, et tu joues.

CONSOLES
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS et Nintendo 3DS
• PlayStation et PlayStation Portable

POUR JOUER
• Sauvegardes rapides, reprise automatique là où tu t'étais arrêté
• Retour arrière et avance rapide
• Manettes Bluetooth (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) et boutons tactiles réglables
• Skins : 9 inclus, et import des skins Delta et Manic EMU
• Résolution augmentée et lissage pour la N64, la DS, la 3DS, la PlayStation et la PSP
• Shaders : plus de 25 effets d'écran (CRT, LCD, lissage, NTSC…), et import de tes shaders RetroArch
• Textures HD : packs de textures des fans pour la NES, la N64, la PSP et la 3DS
• Câble link Game Boy entre deux appareils proches
• Codes de triche
• Succès RetroAchievements

BIBLIOTHÈQUE
• Jaquettes en 3D, fiches des jeux, favoris, recherche
• Cinq thèmes : Liquid Glass (clair ou sombre comme ton appareil), Néon, Rétro 8-bit, Minimal sombre, Pixel Art
• En français, anglais, espagnol, portugais, allemand et italien

GRATUIT
PlayTendo est gratuit, avec des pubs discrètes : jamais pendant une partie. Un achat unique les retire pour toujours, sur tous tes appareils.

IMPORTANT
Aucun jeu ni BIOS n'est fourni : utilise uniquement des copies de jeux que tu possèdes. PlayTendo n'est affilié ni à Nintendo ni à Sony.

PlayTendo s'appuie sur des moteurs libres (licences GPL, MPL) : la liste et leurs licences sont dans l'app, rubrique À propos.
```

## Description — anglais

```
PlayTendo brings your retro games together in one simple, good-looking library.

Add your own games (files, .zip, .7z, .rar): PlayTendo recognizes them, finds their box art and sorts them by console. One tap and you're playing.

CONSOLES
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS and Nintendo 3DS
• PlayStation and PlayStation Portable

PLAY
• Save states, automatic resume right where you left off
• Rewind and fast-forward
• Bluetooth controllers (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) and customizable touch controls
• Skins: 9 included, plus import of Delta and Manic EMU skins
• Higher resolution and smoothing for N64, DS, 3DS, PlayStation and PSP
• Shaders: 25+ screen effects (CRT, LCD, smoothing, NTSC…), plus import of your RetroArch shaders
• HD textures: fan-made texture packs for NES, N64, PSP and 3DS
• Game Boy link cable between two nearby devices
• Cheat codes
• RetroAchievements

LIBRARY
• 3D box art, game details, favorites, search
• Five themes: Liquid Glass (light or dark to match your device), Neon, Retro 8-bit, Minimal Dark, Pixel Art
• In English, French, Spanish, Portuguese, German and Italian

FREE
PlayTendo is free, with unobtrusive ads: never during play. A one-time purchase removes them forever, on all your devices.

IMPORTANT
No games or BIOS files are included: only use copies of games you own. PlayTendo is not affiliated with Nintendo or Sony.

PlayTendo is built on open-source engines (GPL, MPL licenses): the list and their licenses are in the app, under About.
```

---

## Fiches traduites (1.2) — espagnol, portugais (Brésil), allemand, italien

Dans App Store Connect : page de l'app › menu des langues en haut à droite (à côté de « Français ») › « Ajouter une
langue », puis coller chaque champ. Les captures d'écran, l'URL et la catégorie sont reprises de la langue principale.
Achat intégré : page de l'achat « Retirer les pubs » › Localisation de l'App Store › ajouter la langue (nom ≤ 35,
description ≤ 55 caractères). Relu par moi seulement (personne pour vérifier) ; ton informel comme dans l'app (tú,
você, du, tu). L'espagnol d'Espagne sert aussi, par défaut, aux pays hispanophones sans fiche à eux.

### Espagnol (Espagne) — « Spanish (Spain) »

| Champ | Contenu |
|---|---|
| Sous-titre | `Tus juegos retro en una app` |
| Mots-clés | `emulador,retro,juegos,mando,consola,8-bit,16-bit,arcade,shaders,guardar,portátil,pixel,skins` |
| Texte promotionnel | `Una sola biblioteca para tus juegos retro, con carátulas, guardado rápido, rebobinado y mandos. Gratis.` |
| Achat intégré : nom / description | `Quitar los anuncios` / `Quita todos los anuncios, para siempre, en todo.` |

Nouveautés de cette version :
```
• Nuevo tema Liquid Glass: cristal sobre un fondo de color, claro u oscuro según tu dispositivo. Es el tema inicial para los nuevos jugadores; los demás pueden elegirlo en Ajustes › Apariencia › Tema.
• Nueva animación de inicio para Liquid Glass.
• PlayTendo ahora también habla español, portugués (Brasil), alemán e italiano.
• Shaders: más de 25 efectos de pantalla (televisor CRT, pantalla de Game Boy, suavizado de píxeles, señal NTSC…), para elegir en cada consola en el menú de pausa › IMAGEN › Filtro. También puedes añadir tus propios shaders de RetroArch en Ajustes › Shaders.
• Texturas HD: añade packs de texturas creados por fans para NES, N64, PSP y 3DS en Ajustes › Texturas HD. La consola se detecta sola.
• Skins: 9 skins de mando incluidos, e importa los tuyos en Ajustes › Skins, y luego elígelos en el menú de pausa › Skin.
• PSP: nuevo motor PPSSPP 2.0.
• iPhone Duo: pantalla adaptada, plegado o desplegado.
• Correcciones y mejoras.
```

Description :
```
PlayTendo reúne tus juegos retro en una sola biblioteca, bonita y sencilla.

Añade tus propios juegos (archivos, .zip, .7z, .rar): PlayTendo los reconoce, encuentra su carátula y los ordena por consola. Un toque y a jugar.

CONSOLAS
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS y Nintendo 3DS
• PlayStation y PlayStation Portable

PARA JUGAR
• Guardado rápido y reanudación automática justo donde lo dejaste
• Rebobinado y avance rápido
• Mandos Bluetooth (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) y controles táctiles ajustables
• Skins: 9 incluidos, e importación de skins de Delta y Manic EMU
• Mayor resolución y suavizado para N64, DS, 3DS, PlayStation y PSP
• Shaders: más de 25 efectos de pantalla (CRT, LCD, suavizado, NTSC…) e importación de tus shaders de RetroArch
• Texturas HD: packs de texturas de fans para NES, N64, PSP y 3DS
• Cable link de Game Boy entre dos dispositivos cercanos
• Trucos
• Logros de RetroAchievements

BIBLIOTECA
• Carátulas en 3D, fichas de los juegos, favoritos, búsqueda
• Cinco temas: Liquid Glass (claro u oscuro según tu dispositivo), Neón, Retro 8 bits, Minimalista oscuro, Pixel Art
• En español, inglés, francés, portugués, alemán e italiano

GRATIS
PlayTendo es gratis, con anuncios discretos: nunca durante una partida. Una compra única los elimina para siempre, en todos tus dispositivos.

IMPORTANTE
No se incluye ningún juego ni BIOS: usa solo copias de juegos que poseas. PlayTendo no está afiliado a Nintendo ni a Sony.

PlayTendo se basa en motores libres (licencias GPL, MPL): la lista y sus licencias están en la app, en el apartado Acerca de.
```

### Portugais (Brésil) — « Portuguese (Brazil) »

| Champ | Contenu |
|---|---|
| Sous-titre | `Seus jogos retrô em um só app` |
| Mots-clés | `emulador,retrô,jogos,controle,console,8-bit,16-bit,arcade,shaders,salvar,portátil,pixel,skins` |
| Texte promotionnel | `Uma só biblioteca para seus jogos retrô, com capas, estados salvos, retrocesso e controles. Grátis.` |
| Achat intégré : nom / description | `Remover os anúncios` / `Remove todos os anúncios, para sempre, em tudo.` |

Nouveautés de cette version :
```
• Novo tema Liquid Glass: vidro sobre um fundo colorido, claro ou escuro conforme o seu aparelho. É o tema inicial para novos jogadores; os demais podem escolhê-lo em Ajustes › Aparência › Tema.
• Nova animação de abertura para o Liquid Glass.
• O PlayTendo agora também fala espanhol, português (Brasil), alemão e italiano.
• Shaders: mais de 25 efeitos de tela (TV de tubo, tela de Game Boy, suavização de pixels, sinal NTSC…), para escolher em cada console no menu de pausa › IMAGEM › Filtro. Você também pode adicionar seus próprios shaders do RetroArch em Ajustes › Shaders.
• Texturas HD: adicione pacotes de texturas feitos por fãs para NES, N64, PSP e 3DS em Ajustes › Texturas HD. O console é reconhecido sozinho.
• Skins: 9 skins de controle incluídas, e importe as suas em Ajustes › Skins, depois escolha no menu de pausa › Skin.
• PSP: novo motor PPSSPP 2.0.
• iPhone Duo: tela adaptada, dobrado ou aberto.
• Correções e melhorias.
```

Description :
```
O PlayTendo reúne seus jogos retrô em uma só biblioteca, bonita e simples.

Adicione seus próprios jogos (arquivos, .zip, .7z, .rar): o PlayTendo os reconhece, encontra a capa e organiza tudo por console. Um toque e você já está jogando.

CONSOLES
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS e Nintendo 3DS
• PlayStation e PlayStation Portable

PARA JOGAR
• Estados salvos e retomada automática de onde você parou
• Retrocesso e avanço rápido
• Controles Bluetooth (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) e botões de toque ajustáveis
• Skins: 9 incluídas, além da importação de skins do Delta e do Manic EMU
• Resolução maior e suavização para N64, DS, 3DS, PlayStation e PSP
• Shaders: mais de 25 efeitos de tela (CRT, LCD, suavização, NTSC…) e importação dos seus shaders do RetroArch
• Texturas HD: pacotes de texturas de fãs para NES, N64, PSP e 3DS
• Cabo link de Game Boy entre dois aparelhos próximos
• Códigos de trapaça
• Conquistas do RetroAchievements

BIBLIOTECA
• Capas em 3D, fichas dos jogos, favoritos, busca
• Cinco temas: Liquid Glass (claro ou escuro conforme o seu aparelho), Neon, Retrô 8 bits, Minimalista escuro, Pixel Art
• Em português, inglês, francês, espanhol, alemão e italiano

GRÁTIS
O PlayTendo é grátis, com anúncios discretos: nunca durante uma partida. Uma compra única remove os anúncios para sempre, em todos os seus aparelhos.

IMPORTANTE
Nenhum jogo nem BIOS está incluído: use somente cópias de jogos que você possui. O PlayTendo não é afiliado à Nintendo nem à Sony.

O PlayTendo usa motores de código aberto (licenças GPL, MPL): a lista e as licenças estão no app, em Sobre.
```

### Allemand — « German »

| Champ | Contenu |
|---|---|
| Sous-titre | `Deine Retro-Spiele, eine App` |
| Mots-clés | `Emulator,Retro,Spiele,Controller,Konsole,8-Bit,16-Bit,Arcade,Shader,Speichern,Handheld,Skins` |
| Texte promotionnel | `Eine Bibliothek für deine Retro-Spiele, mit Covern, Speicherständen, Zurückspulen und Controllern. Kostenlos.` |
| Achat intégré : nom / description | `Werbung entfernen` / `Entfernt alle Werbung, für immer, auf allen Geräten.` |

Nouveautés de cette version :
```
• Neues Thema Liquid Glass: Glas auf farbigem Hintergrund, hell oder dunkel wie dein Gerät. Neue Spieler starten damit; alle anderen finden es unter Einstellungen › Darstellung › Thema.
• Neue Startanimation für Liquid Glass.
• PlayTendo spricht jetzt auch Spanisch, Portugiesisch (Brasilien), Deutsch und Italienisch.
• Shader: über 25 Bildschirmeffekte (Röhrenfernseher, Game-Boy-Display, Pixelglättung, NTSC-Signal…), pro Konsole wählbar im Pausenmenü › BILD › Filter. Eigene RetroArch-Shader kannst du unter Einstellungen › Shader hinzufügen.
• HD-Texturen: Füge unter Einstellungen › HD-Texturen von Fans erstellte Texturpakete für NES, N64, PSP und 3DS hinzu. Die Konsole wird automatisch erkannt.
• Skins: 9 Controller-Skins enthalten, eigene Skins importierst du unter Einstellungen › Skins und wählst sie im Pausenmenü › Skin.
• PSP: neuer Emulator-Kern PPSSPP 2.0.
• iPhone Duo: angepasste Anzeige, zugeklappt wie aufgeklappt.
• Fehlerbehebungen und Verbesserungen.
```

Description :
```
PlayTendo vereint deine Retro-Spiele in einer einzigen, schönen und einfachen Bibliothek.

Füge deine eigenen Spiele hinzu (Dateien, .zip, .7z, .rar): PlayTendo erkennt sie, findet ihr Cover und sortiert sie nach Konsole. Einmal tippen, und du spielst.

KONSOLEN
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS und Nintendo 3DS
• PlayStation und PlayStation Portable

SPIELEN
• Speicherstände und automatisches Fortsetzen genau dort, wo du aufgehört hast
• Zurückspulen und Vorspulen
• Bluetooth-Controller (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) und anpassbare Touch-Steuerung
• Skins: 9 enthalten, dazu Import von Delta- und Manic-EMU-Skins
• Höhere Auflösung und Kantenglättung für N64, DS, 3DS, PlayStation und PSP
• Shader: über 25 Bildschirmeffekte (CRT, LCD, Glättung, NTSC…) und Import eigener RetroArch-Shader
• HD-Texturen: Texturpakete von Fans für NES, N64, PSP und 3DS
• Game-Boy-Linkkabel zwischen zwei Geräten in der Nähe
• Cheat-Codes
• RetroAchievements-Erfolge

BIBLIOTHEK
• 3D-Cover, Spieldetails, Favoriten, Suche
• Fünf Themen: Liquid Glass (hell oder dunkel wie dein Gerät), Neon, Retro 8-Bit, Minimal dunkel, Pixel Art
• Auf Deutsch, Englisch, Französisch, Spanisch, Portugiesisch und Italienisch

KOSTENLOS
PlayTendo ist kostenlos, mit dezenter Werbung: niemals während des Spielens. Ein einmaliger Kauf entfernt sie für immer, auf allen deinen Geräten.

WICHTIG
Es sind keine Spiele und kein BIOS enthalten: Verwende nur Kopien von Spielen, die du besitzt. PlayTendo ist weder mit Nintendo noch mit Sony verbunden.

PlayTendo basiert auf freien Emulationskernen (Lizenzen GPL, MPL): Die Liste und ihre Lizenzen findest du in der App unter „Über“.
```

### Italien — « Italian »

| Champ | Contenu |
|---|---|
| Sous-titre | `I tuoi giochi retrò in un'app` |
| Mots-clés | `emulatore,retrò,giochi,controller,console,8-bit,16-bit,arcade,shader,salvataggi,portatile,skin` |
| Texte promotionnel | `Un'unica libreria per i tuoi giochi retrò, con copertine, salvataggi rapidi, riavvolgimento e controller. Gratis.` |
| Achat intégré : nom / description | `Rimuovi la pubblicità` / `Rimuove la pubblicità per sempre, su ogni dispositivo.` |

Nouveautés de cette version :
```
• Nuovo tema Liquid Glass: vetro su uno sfondo colorato, chiaro o scuro come il tuo dispositivo. È il tema iniziale per i nuovi giocatori; gli altri lo trovano in Impostazioni › Aspetto › Tema.
• Nuova animazione di avvio per Liquid Glass.
• PlayTendo ora parla anche spagnolo, portoghese (Brasile), tedesco e italiano.
• Shader: oltre 25 effetti schermo (TV a tubo catodico, schermo del Game Boy, levigatura dei pixel, segnale NTSC…), da scegliere per ogni console nel menu di pausa › IMMAGINE › Filtro. Puoi anche aggiungere i tuoi shader di RetroArch in Impostazioni › Shader.
• Texture HD: aggiungi pacchetti di texture creati dai fan per NES, N64, PSP e 3DS in Impostazioni › Texture HD. La console viene riconosciuta da sola.
• Skin: 9 skin dei controlli incluse, e importa le tue in Impostazioni › Skin, poi sceglile nel menu di pausa › Skin.
• PSP: nuovo motore PPSSPP 2.0.
• iPhone Duo: schermo adattato, chiuso o aperto.
• Correzioni e miglioramenti.
```

Description :
```
PlayTendo riunisce i tuoi giochi retrò in un'unica libreria, bella e semplice.

Aggiungi i tuoi giochi (file, .zip, .7z, .rar): PlayTendo li riconosce, trova la copertina e li ordina per console. Un tocco e stai già giocando.

CONSOLE
• NES, Super NES, Nintendo 64
• Game Boy, Game Boy Color, Game Boy Advance
• Nintendo DS e Nintendo 3DS
• PlayStation e PlayStation Portable

PER GIOCARE
• Salvataggi rapidi e ripresa automatica da dove avevi lasciato
• Riavvolgimento e avanti veloce
• Controller Bluetooth (PlayStation, Xbox, Switch, Backbone, Razer Kishi…) e comandi touch personalizzabili
• Skin: 9 incluse, più l'importazione delle skin di Delta e Manic EMU
• Risoluzione aumentata e smussatura per N64, DS, 3DS, PlayStation e PSP
• Shader: oltre 25 effetti schermo (CRT, LCD, levigatura, NTSC…) e importazione dei tuoi shader di RetroArch
• Texture HD: pacchetti di texture dei fan per NES, N64, PSP e 3DS
• Cavo link Game Boy tra due dispositivi vicini
• Trucchi
• Obiettivi RetroAchievements

LIBRERIA
• Copertine in 3D, schede dei giochi, preferiti, ricerca
• Cinque temi: Liquid Glass (chiaro o scuro come il tuo dispositivo), Neon, Retrò 8-bit, Minimal scuro, Pixel Art
• In italiano, inglese, francese, spagnolo, portoghese e tedesco

GRATIS
PlayTendo è gratuito, con pubblicità discrete: mai durante una partita. Un acquisto unico la rimuove per sempre, su tutti i tuoi dispositivi.

IMPORTANTE
Nessun gioco né BIOS è incluso: usa solo copie di giochi che possiedi. PlayTendo non è affiliato né a Nintendo né a Sony.

PlayTendo si basa su motori open source (licenze GPL, MPL): l'elenco e le relative licenze sono nell'app, nella sezione Info.
```

---

## Achat intégré « Retirer les pubs »

| Champ | Contenu |
|---|---|
| Type | Non consommable |
| Nom de référence (interne) | `Retirer les pubs` |
| ID produit | `com.playtendo.app.removeads` (exactement, c'est celui du code) |
| Prix | 5,99 € en France (pays de référence États-Unis : 4,99 $, palier équivalent) |
| Nom affiché FR / EN | `Retirer les pubs` / `Remove ads` |
| Description FR | `Retire toutes les pubs de PlayTendo, pour toujours, sur tous tes appareils.` |
| Description EN | `Removes all ads from PlayTendo, forever, on all your devices.` |
| Capture pour l'examen | Réglages › « PlayTendo sans pubs » (la rubrique avec le bouton et le prix) |
| Partage familial | Au choix (oui = un achat pour toute la famille) |

---

## Confidentialité de l'app (questionnaire « App Privacy »)

Réponses venant du kit de pubs de Google (AdMob), d'après la page de Google
« Data disclosure » pour l'App Store (à relire au moment de remplir : Google la met à jour).

Plus les rapports de problème de la 1.2 (Réglages › Un souci ? › Envoyer un rapport : journal + e-mail et message facultatifs), déclarés le 2026-12-24.

**Collectez-vous des données ?** Oui (Google AdMob, et les rapports de problème).

| Type de donnée | Utilisation | Liée à l'identité ? | Sert au suivi ? |
|---|---|---|---|
| Localisation approximative (déduite de l'adresse IP) | Publicité tierce, analyse | Non | Oui |
| Identifiant de l'appareil (identifiant publicitaire, si le suivi est autorisé) | Publicité tierce, analyse | Non | Oui |
| Données publicitaires (pubs vues, touchées) | Publicité tierce, analyse | Non | Oui |
| Interactions avec le produit | Publicité tierce, analyse | Non | Oui |
| Données de plantage | Publicité tierce, analyse | Non | Non |
| Données de performance | Publicité tierce, analyse | Non | Non |
| Autres données de diagnostic | Publicité tierce, analyse, fonctionnalité de l'app (journal des rapports) | Oui (un rapport peut contenir l'e-mail) | Non |
| Coordonnées › Adresse e-mail (rapport, facultatif) | Fonctionnalité de l'app | Oui | Non |
| Contenu utilisateur › Assistance client (message du rapport, facultatif) | Fonctionnalité de l'app | Oui | Non |

Rien d'autre : pas de nom, de contacts, de photos, de paiement (l'achat passe par Apple), d'historique de
navigation. Les jeux et sauvegardes ne quittent pas l'appareil. Rapports gardés au plus 6 mois (page de confidentialité).

---

## Classification par âge

Questionnaire : tout à « Aucun » / « Non » (pas de violence, de contenu sexuel, de jeux d'argent, d'accès web libre ni
de contenu créé par les utilisateurs dans l'app elle-même). Les pubs étant réglées sur « 12 ans et plus » au maximum,
choisir la classe d'âge qui couvre ce niveau si le questionnaire le demande (probablement **13+** dans les classes
d'Apple de 2025 : 4+, 9+, 13+, 16+, 18+). À vérifier sur le questionnaire au moment de le remplir.

---

## Chiffrement (export)

Déjà réglé dans l'app (`ITSAppUsesNonExemptEncryption` = NO : seulement le HTTPS d'Apple). App Store Connect ne
posera pas la question.

---

## Notes pour l'examinateur d'Apple (App Review)

```
PlayTendo is a multi-system emulator (guideline 4.7). It does not include, download or link to any game, BIOS or ROM: users add their own legally obtained game files through the Files app or the "+" button.

How to test:
1. Download the free, open-source Game Boy homebrew game "Tobu Tobu Girl" by Tangram Games: https://tangramgames.itch.io/tobutobugirl (click "Download Now", then "No thanks, just take me to the downloads", and download the game file; PlayTendo accepts both .gb and .zip).
2. In PlayTendo, tap "+" (top right), choose the downloaded file.
3. The game appears in the library; tap it, then tap Play.

The app is free with AdMob ads (banner in the library, interstitial when leaving a game, never during play). The "Remove ads" non-consumable purchase is in Settings (gear icon) › "PlayTendo without ads", together with "Restore purchases".

No just-in-time compilation (JIT) is used: all engines run in interpreter mode. The App Store build supports exactly these systems and nothing else: NES, Super Nintendo, Nintendo 64, Game Boy, Game Boy Color, Game Boy Advance, Nintendo DS, Nintendo 3DS, PlayStation and PSP. There is no hidden, locked, remotely enabled or server-controlled feature.
PlayTendo's source code is public under GPL-3.0: https://github.com/Cyph3rNoob/PlayTendo. The same repository also builds a separate version for computers and sideloading that has more systems; that code is removed at compile time from the App Store build (PLAYTENDO_APPSTORE build setting), so it is not present in this binary at all.
No account is required. RetroAchievements sign-in (Settings › Online) is optional and uses the user's own retroachievements.org account.

Skins: the 9 controller skins included in the app were made by their authors (aphaits, starvingartist), who allow them to be reused and shared with credit. They carry no console maker logo; the only marking is the system name "PSP" on the PSP skin, which identifies the supported system, like the system names in the app description; they are credited in Settings › Skins and in About › Credits. Users can also import their own Delta (.deltaskin) or Manic EMU (.manicskin) skin files from Settings › Skins.
```

---

## Captures d'écran à fournir

| Appareil | Taille | Où les prendre |
|---|---|---|
| iPhone 6,9 pouces (obligatoire) | 1320 × 2868 (portrait) ou 2868 × 1320 (paysage) | Simulateur « iPhone 17 Pro Max » (⌘S dans le simulateur) |
| iPad 13 pouces (obligatoire, l'app tourne sur iPad) | 2064 × 2752 ou 2752 × 2064 | Simulateur « iPad Pro 13 pouces » |

3 à 10 par appareil. Conseillé, dans l'ordre :
1. La bibliothèque pleine de jaquettes (thème Liquid Glass, celui de départ ; une en clair, une en sombre).
2. Un jeu en paysage avec les boutons tactiles.
3. Un jeu DS ou 3DS (deux écrans).
4. Le menu pause (sauvegarde, retour arrière, filtres).
5. Une fiche de jeu.
6. Les thèmes (Néon, Rétro 8-bit ou Pixel Art).

Attention : uniquement des jeux que tu as le droit de montrer. Les jaquettes et écrans de jeux du commerce sont à leurs
éditeurs ; Apple refuse parfois des captures montrant des jeux Nintendo. Le plus sûr : des homebrews gratuits, ou des
captures où la bibliothèque est floutée/recadrée.
