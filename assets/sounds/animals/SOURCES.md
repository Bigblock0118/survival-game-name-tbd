# Animal sound sources

Animal calls, alarms and footsteps (asked for by Block, playtest 2026-12-19).
Block chose free public-domain (CC0) recordings for them (question 790), so the files here are cut from CC0 recordings on Freesound (freesound.org), listed below with the author's name.
CC0 needs no credit; the authors are listed anyway, with thanks, and so the source of every file can be checked.
Each licence was read from the recording's own Freesound page when it was picked.

Since 2026-12-24 (asked for by Kyle: "use 4 different clips") every recorded sound picks at random from four clips, `<sound>_1.ogg` to `<sound>_4.ogg` (`files` in `data/sound.json` "animals" "sounds").
They are listed in `tools/audio/animal_clips.json` and built by `tools/audio/build_animals.py`, which downloads each recording's Freesound preview, cuts it with `tools/audio/cut_recording.py` (the settings in the Cut column), encodes it as Ogg Vorbis (22 050 Hz mono, quality 3) and writes the table below.
Where one recording holds several calls, more than one clip is cut from it (`--rank 1` and up take the next-best windows, `--start` a set time).

<!-- BEGIN recorded clips (tools/audio/build_animals.py) -->
| File | Recording (Freesound) | Author | Licence | Cut |
|---|---|---|---|---|
| `aurochs_bellow_1.ogg` | [Bovines - Cattle; Loud Bellow from Hereford Bull](https://freesound.org/people/TheKingOfGeeks360/sounds/827111/) | TheKingOfGeeks360 | CC0 | `--len 2.5 --hp 60` |
| `aurochs_bellow_2.ogg` | [Cows moo at 10m in an estancia of Tierra del fuego (Argentina).](https://freesound.org/people/felix.blume/sounds/117795/) | felix.blume | CC0 | `--len 2.5 --hp 60` |
| `aurochs_bellow_3.ogg` | [Cow mooing in south of France (Limousin)](https://freesound.org/people/felix.blume/sounds/163727/) | felix.blume | CC0 | `--len 2.5 --hp 60` |
| `aurochs_bellow_4.ogg` | [Cow moo #8](https://freesound.org/people/spurioustransients/sounds/513565/) | spurioustransients | CC0 | `--len 2.5 --hp 60` |
| `bear_growl_1.ogg` | [Grizzly Bear growl eating](https://freesound.org/people/Nivatius/sounds/519599/) | Nivatius | CC0 | `--start 9.4 --len 4.0 --hp 60 --lp 8000` |
| `bear_growl_2.ogg` | [Bear Angry Growl](https://freesound.org/people/celldroid/sounds/763026/) | celldroid | CC0 | `--start 2.0 --len 3.0 --hp 60 --lp 8000` |
| `bear_growl_3.ogg` | [R19-13-Bear Roaring.wav](https://freesound.org/people/craigsmith/sounds/479825/) | craigsmith | CC0 | `--len 3.0 --rank 1 --hp 60 --lp 8000` |
| `bear_growl_4.ogg` | [Grizzly Bear growl eating](https://freesound.org/people/Nivatius/sounds/519599/) | Nivatius | CC0 | `--len 3.0 --rank 3 --hp 60 --lp 8000` |
| `bear_huff_1.ogg` | [Grizzly Bear growl eating](https://freesound.org/people/Nivatius/sounds/519599/) | Nivatius | CC0 | `--start 49.8 --len 1.3 --hp 60 --lp 8000` |
| `bear_huff_2.ogg` | [running grizzly.mp3](https://freesound.org/people/Nivatius/sounds/519600/) | Nivatius | CC0 | `--len 1.3 --hp 60 --lp 8000` |
| `bear_huff_3.ogg` | [running grizzly.mp3](https://freesound.org/people/Nivatius/sounds/519600/) | Nivatius | CC0 | `--len 1.3 --rank 1 --hp 60 --lp 8000` |
| `bear_huff_4.ogg` | [Bear Angry Growl](https://freesound.org/people/celldroid/sounds/763026/) | celldroid | CC0 | `--len 1.3 --rank 2 --hp 60 --lp 8000` |
| `bear_roar_1.ogg` | [Grizzly Bear growl eating](https://freesound.org/people/Nivatius/sounds/519599/) | Nivatius | CC0 | `--start 26.4 --len 2.8 --hp 60 --lp 8000` |
| `bear_roar_2.ogg` | [R19-13-Bear Roaring.wav](https://freesound.org/people/craigsmith/sounds/479825/) | craigsmith | CC0 | `--len 2.8 --hp 60 --lp 8000` |
| `bear_roar_3.ogg` | [Bear Angry Growl](https://freesound.org/people/celldroid/sounds/763026/) | celldroid | CC0 | `--len 2.0 --rank 1 --hp 60 --lp 8000` |
| `bear_roar_4.ogg` | [R19-13-Bear Roaring.wav](https://freesound.org/people/craigsmith/sounds/479825/) | craigsmith | CC0 | `--len 2.8 --rank 1 --hp 60 --lp 8000` |
| `boar_grunt_1_1.ogg` | [Wild boars](https://freesound.org/people/felix.blume/sounds/612995/) | felix.blume | CC0 | `--len 2.0 --hp 60` |
| `boar_grunt_1_2.ogg` | [Pig grunts](https://freesound.org/people/gerainsan/sounds/421734/) | gerainsan | CC0 | `--len 1.5 --hp 60` |
| `boar_grunt_1_3.ogg` | [A pig grunting, grumbling and falling asleep (France, Limousin)](https://freesound.org/people/felix.blume/sounds/158746/) | felix.blume | CC0 | `--len 1.5 --hp 60` |
| `boar_grunt_1_4.ogg` | [Wild boars](https://freesound.org/people/felix.blume/sounds/612995/) | felix.blume | CC0 | `--len 2.0 --rank 1 --hp 60` |
| `boar_grunt_2_1.ogg` | [wild boars bassing](https://freesound.org/people/bruno.auzet/sounds/810908/) | bruno.auzet | CC0 | `--len 1.0 --hp 60` |
| `boar_grunt_2_2.ogg` | [wild boars bassing](https://freesound.org/people/bruno.auzet/sounds/810908/) | bruno.auzet | CC0 | `--len 1.0 --rank 1 --hp 60` |
| `boar_grunt_2_3.ogg` | [pig grunting and foraging.wav](https://freesound.org/people/odilonmarcenaro/sounds/121949/) | odilonmarcenaro | CC0 | `--len 1.0 --hp 60` |
| `boar_grunt_2_4.ogg` | [Pig grunts.wav](https://freesound.org/people/nomerodin1/sounds/652361/) | nomerodin1 | CC0 | `--len 1.0 --hp 60` |
| `boar_snort_1.ogg` | [Pig - Multiple Snorts 1 - 96kHz.wav](https://freesound.org/people/JarredGibb/sounds/233184/) | JarredGibb | CC0 | `--len 1.0 --hp 100` |
| `boar_snort_2.ogg` | [Pig - Snort 4 - 96kHz.wav](https://freesound.org/people/JarredGibb/sounds/233163/) | JarredGibb | CC0 | `--len 0.4 --hp 100` |
| `boar_snort_3.ogg` | [Pig - Snort 7 - 96kHz.wav](https://freesound.org/people/JarredGibb/sounds/233164/) | JarredGibb | CC0 | `--len 0.6 --hp 100` |
| `boar_snort_4.ogg` | [Pig - Multiple Snorts 1 - 96kHz.wav](https://freesound.org/people/JarredGibb/sounds/233184/) | JarredGibb | CC0 | `--len 1.0 --rank 1 --hp 100` |
| `boar_squeal_1.ogg` | [wild boar squeak field recording with tascam dr-70d & Rode NTG4+](https://freesound.org/people/Garuda1982/sounds/425241/) | Garuda1982 | CC0 | `--len 1.2 --hp 300` |
| `boar_squeal_2.ogg` | [Pig in slop squealing](https://freesound.org/people/mrmunk/sounds/344972/) | mrmunk | CC0 | `--len 1.2 --hp 300` |
| `boar_squeal_3.ogg` | [Pig Squealing.mp3](https://freesound.org/people/TheAcidRomance/sounds/260640/) | TheAcidRomance | CC0 | `--len 1.2 --hp 300` |
| `boar_squeal_4.ogg` | [Pigs are squealing](https://freesound.org/people/BBlackERs/sounds/579553/) | BBlackERs | CC0 | `--len 1.2 --hp 300` |
| `deer_bark_1.ogg` | [barkingroedeer.wav](https://freesound.org/people/raoul_slayer/sounds/203593/) | raoul_slayer | CC0 | `--len 2.2 --hp 150` |
| `deer_bark_2.ogg` | [Deer barking.m4a](https://freesound.org/people/Spamanator/sounds/569926/) | Spamanator | CC0 | `--len 2.2 --hp 150` |
| `deer_bark_3.ogg` | [Deers barking at sunset](https://freesound.org/people/mattl83/sounds/710264/) | mattl83 | CC0 | `--len 2.2 --hp 150` |
| `deer_bark_4.ogg` | [Deer barking](https://freesound.org/people/Katerios/sounds/795554/) | Katerios | CC0 | `--len 2.2 --hp 150` |
| `deer_bleat_1.ogg` | [baby deer4.wav](https://freesound.org/people/motchka/sounds/369795/) | motchka | CC0 | `--len 1.0 --hp 200` |
| `deer_bleat_2.ogg` | [baby deer3.wav](https://freesound.org/people/motchka/sounds/369796/) | motchka | CC0 | `--len 1.0 --hp 200` |
| `deer_bleat_3.ogg` | [Deer Meewing 01.wav](https://freesound.org/people/msantoro11/sounds/351113/) | msantoro11 | CC0 | `--len 1.0 --hp 200 --rank 3` |
| `deer_bleat_4.ogg` | [Deer Meewing 01.wav](https://freesound.org/people/msantoro11/sounds/351113/) | msantoro11 | CC0 | `--len 1.0 --hp 200` |
| `deer_roar_1.ogg` | [Deer rut - Brame Cerf .wav](https://freesound.org/people/L.Finck/sounds/653532/) | L.Finck | CC0 | `--len 4.5 --hp 60` |
| `deer_roar_2.ogg` | [Deer rut - Brame Cerf 02.wav](https://freesound.org/people/L.Finck/sounds/653533/) | L.Finck | CC0 | `--len 4.5 --hp 60` |
| `deer_roar_3.ogg` | [250910_22h43 Gergueil D104 - Brame](https://freesound.org/people/Sadiquecat/sounds/826421/) | Sadiquecat | CC0 | `--len 4.5 --hp 60` |
| `deer_roar_4.ogg` | [Brame Cerf Chavanon 2026 - Actus Limousin](https://freesound.org/people/Actus_Limousin/sounds/871707/) | Actus_Limousin | CC0 | `--len 4.5 --hp 60` |
| `dolphin_call_1.ogg` | [Dolphin screaming underwater in Caribbean Sea (Mexico)](https://freesound.org/people/felix.blume/sounds/161691/) | felix.blume | CC0 | `--len 1.5 --hp 300` |
| `dolphin_call_2.ogg` | [Atlantic Spotted Dolphins off the coast of La Gomera, Canary Islands](https://freesound.org/people/geraldfiebig/sounds/385796/) | geraldfiebig | CC0 | `--len 1.5 --hp 300` |
| `dolphin_call_3.ogg` | [G12-15-Dolphins Underwater.wav](https://freesound.org/people/craigsmith/sounds/437947/) | craigsmith | CC0 | `--len 1.5 --hp 300` |
| `dolphin_call_4.ogg` | [Dolphin screaming underwater in Caribbean Sea (Mexico)](https://freesound.org/people/felix.blume/sounds/161691/) | felix.blume | CC0 | `--len 1.5 --rank 1 --hp 300` |
| `duck_alarm_1.ogg` | [Mallard Duck Quack Flying Away.wav](https://freesound.org/people/WavJunction.com/sounds/456770/) | WavJunction.com | CC0 | `--len 2.0 --hp 200` |
| `duck_alarm_2.ogg` | [mallard and mandarin ducks (with take off)](https://freesound.org/people/pillonoise/sounds/263104/) | pillonoise | CC0 | `--len 2.0 --hp 200` |
| `duck_alarm_3.ogg` | [North Yorks Mallard Frenzy.flac](https://freesound.org/people/Iggyf/sounds/324087/) | Iggyf | CC0 | `--len 2.0 --hp 200` |
| `duck_alarm_4.ogg` | [Mallards at the bay.wav](https://freesound.org/people/straget/sounds/411849/) | straget | CC0 | `--len 2.0 --hp 200` |
| `duck_quack_1.ogg` | [Duck_quack_1_Sweden.wav](https://freesound.org/people/calodas/sounds/188376/) | calodas | CC0 | `--len 2.0 --hp 200` |
| `duck_quack_2.ogg` | [Duck_quack_2_Sweden.wav](https://freesound.org/people/calodas/sounds/188375/) | calodas | CC0 | `--len 2.0 --hp 200` |
| `duck_quack_3.ogg` | [DUCK - 1](https://freesound.org/people/SamuelGremaud/sounds/517788/) | SamuelGremaud | CC0 | `--len 2.0 --hp 200` |
| `duck_quack_4.ogg` | [Ducks, mostly Mallard, High Park, Toronto (2012).wav](https://freesound.org/people/TRP/sounds/616827/) | TRP | CC0 | `--len 2.0 --hp 200` |
| `fish_splash_1.ogg` | [Fish Splashing Release 1.wav](https://freesound.org/people/paulprit/sounds/507094/) | paulprit | CC0 | `--len 1.0 --hp 100` |
| `fish_splash_2.ogg` | [Tiny Splash](https://freesound.org/people/dslrguide/sounds/321490/) | dslrguide | CC0 | `--len 1.0 --hp 100` |
| `fish_splash_3.ogg` | [Fish Jumping Splash 1.wav](https://freesound.org/people/paulprit/sounds/507092/) | paulprit | CC0 | `--len 1.0 --hp 100` |
| `fish_splash_4.ogg` | [Fish Jumping Splash 2.wav](https://freesound.org/people/paulprit/sounds/507091/) | paulprit | CC0 | `--len 1.0 --hp 100` |
| `fox_bark_1.ogg` | [Fox Barking](https://freesound.org/people/gadzooks/sounds/397655/) | gadzooks | CC0 | `--len 2.5 --hp 200` |
| `fox_bark_2.ogg` | [foxBark2.wav](https://freesound.org/people/Setzilla/sounds/173208/) | Setzilla | CC0 | `--len 2.0 --hp 200` |
| `fox_bark_3.ogg` | [Urban Fox Barking at Night](https://freesound.org/people/qubodup/sounds/854733/) | qubodup | CC0 | `--len 2.5 --hp 200` |
| `fox_bark_4.ogg` | [Fox barking in Riverdale](https://freesound.org/people/SoundsLikeYukon/sounds/865257/) | SoundsLikeYukon | CC0 | `--len 2.5 --hp 200` |
| `fox_scream_1.ogg` | [Fox scream in the forest](https://freesound.org/people/nielstii/sounds/554308/) | nielstii | CC0 | `--len 1.6 --hp 300` |
| `fox_scream_2.ogg` | [Fox Screams](https://freesound.org/people/Soundburst/sounds/634005/) | Soundburst | CC0 | `--len 1.6 --hp 300` |
| `fox_scream_3.ogg` | [Fox Scream Mating Call](https://freesound.org/people/drewtait/sounds/676376/) | drewtait | CC0 | `--len 1.6 --hp 300` |
| `fox_scream_4.ogg` | [Fox screaming during the night](https://freesound.org/people/felix.blume/sounds/832436/) | felix.blume | CC0 | `--len 1.6 --hp 300` |
| `fox_yelp_1.ogg` | [26-angry fox.wav](https://freesound.org/people/tilano408/sounds/445658/) | tilano408 | CC0 | `--len 0.6 --hp 200` |
| `fox_yelp_2.ogg` | [27-hungry fox.wav](https://freesound.org/people/tilano408/sounds/445659/) | tilano408 | CC0 | `--len 0.6 --hp 200` |
| `fox_yelp_3.ogg` | [Quarrelling Foxes](https://freesound.org/people/naturenotesuk/sounds/530123/) | naturenotesuk | CC0 | `--len 0.6 --hp 200` |
| `fox_yelp_4.ogg` | [Quarrelling Foxes](https://freesound.org/people/naturenotesuk/sounds/530123/) | naturenotesuk | CC0 | `--len 0.6 --rank 1 --hp 200` |
| `goat_bleat_1.ogg` | [Single Goat Bleating 2x](https://freesound.org/people/Kinoton/sounds/581240/) | Kinoton | CC0 | `--len 1.2 --hp 150` |
| `goat_bleat_2.ogg` | [Baby goat bleating](https://freesound.org/people/jsbarrett/sounds/200333/) | jsbarrett | CC0 | `--len 1.2 --hp 150` |
| `goat_bleat_3.ogg` | [Goat bleating](https://freesound.org/people/papimre/sounds/842964/) | papimre | CC0 | `--len 1.2 --hp 150` |
| `goat_bleat_4.ogg` | [Bleating Goat](https://freesound.org/people/aisselles/sounds/722658/) | aisselles | CC0 | `--len 1.2 --hp 150` |
| `goose_hiss_1.ogg` | [Goose Hiss](https://freesound.org/people/el_boss/sounds/740195/) | el_boss | CC0 | `--len 1.5 --hp 300` |
| `goose_hiss_2.ogg` | [Waterfowl - White Chinese Goose; Hiss](https://freesound.org/people/TheKingOfGeeks360/sounds/844558/) | TheKingOfGeeks360 | CC0 | `--len 1.5 --hp 300` |
| `goose_hiss_3.ogg` | [Goose Hissing At Me.aiff](https://freesound.org/people/ChunaawChika09/sounds/581156/) | ChunaawChika09 | CC0 | `--len 1.5 --hp 300` |
| `goose_hiss_4.ogg` | [Goose Hissing At Me.aiff](https://freesound.org/people/ChunaawChika09/sounds/581156/) | ChunaawChika09 | CC0 | `--len 1.5 --rank 1 --hp 300` |
| `goose_honk_1.ogg` | [Goose Honks - Multiple](https://freesound.org/people/el_boss/sounds/740196/) | el_boss | CC0 | `--len 2.0 --hp 200` |
| `goose_honk_2.ogg` | [Canada Geese Honks](https://freesound.org/people/Kinoton/sounds/423346/) | Kinoton | CC0 | `--len 2.0 --hp 200` |
| `goose_honk_3.ogg` | [200427 Canada Goose honks single fly by, roof TORONTO 11am.wav](https://freesound.org/people/TRP/sounds/567035/) | TRP | CC0 | `--len 2.0 --hp 200` |
| `goose_honk_4.ogg` | [Canada Goose Chatter](https://freesound.org/people/qubodup/sounds/859152/) | qubodup | CC0 | `--len 2.0 --hp 200` |
| `grouse_call_1.ogg` | [Pic-de-bure-lagopedes.wav](https://freesound.org/people/aurelien.leveque/sounds/588558/) | aurelien.leveque | CC0 | `--len 2.0 --rank 1 --hp 300` |
| `grouse_call_2.ogg` | [Pic-de-bure-lagopedes.wav](https://freesound.org/people/aurelien.leveque/sounds/588558/) | aurelien.leveque | CC0 | `--len 2.0 --rank 2 --hp 300` |
| `grouse_call_3.ogg` | [Pic-de-bure-lagopedes.wav](https://freesound.org/people/aurelien.leveque/sounds/588558/) | aurelien.leveque | CC0 | `--len 2.0 --rank 0 --hp 300` |
| `grouse_call_4.ogg` | [Pic-de-bure-lagopedes.wav](https://freesound.org/people/aurelien.leveque/sounds/588558/) | aurelien.leveque | CC0 | `--len 2.0 --rank 3 --hp 300` |
| `grouse_flush_1.ogg` | [Beating wings of a pigeon](https://freesound.org/people/gerardcatala/sounds/153277/) | gerardcatala | CC0 | `--len 1.2 --hp 150` |
| `grouse_flush_2.ogg` | [pigeon_take_off](https://freesound.org/people/sinewave1kHz/sounds/207387/) | sinewave1kHz | CC0 | `--len 1.5 --hp 150` |
| `grouse_flush_3.ogg` | [bird scare fly away](https://freesound.org/people/supaluci/sounds/872635/) | supaluci | CC0 | `--len 1.2 --hp 150` |
| `grouse_flush_4.ogg` | [Bird chirps then takes off flapping wings .wav](https://freesound.org/people/Ambient-X/sounds/682534/) | Ambient-X | CC0 | `--len 1.5 --hp 150` |
| `gull_call_1.ogg` | [Herring Gull 2.wav](https://freesound.org/people/Canardo55/sounds/538015/) | Canardo55 | CC0 | `--len 2.0 --hp 300` |
| `gull_call_2.ogg` | [Herring Gull 1.wav](https://freesound.org/people/Canardo55/sounds/538016/) | Canardo55 | CC0 | `--len 2.0 --hp 300` |
| `gull_call_3.ogg` | [Herring Gulls overhead](https://freesound.org/people/Sandy-Ogilvie/sounds/818829/) | Sandy-Ogilvie | CC0 | `--len 2.0 --hp 300` |
| `gull_call_4.ogg` | [Herring Gull passing over roof](https://freesound.org/people/genghisattenborough/sounds/744592/) | genghisattenborough | CC0 | `--len 2.0 --hp 300` |
| `hare_thump_1.ogg` | [Rabbit Thump on Soil](https://freesound.org/people/kessir/sounds/386007/) | kessir | CC0 | `--len 0.8 --hp 40 --denoise 0.5` |
| `hare_thump_2.ogg` | [Rabbit Thump on Soil](https://freesound.org/people/kessir/sounds/386007/) | kessir | CC0 | `--len 0.8 --rank 1 --hp 40 --denoise 0.5` |
| `puffin_call_1.ogg` | [Puffin sound](https://freesound.org/people/shengjung425/sounds/736424/) | shengjung425 | CC0 | `--len 2.0 --hp 150` |
| `puffin_call_2.ogg` | [Puffin sound](https://freesound.org/people/shengjung425/sounds/736424/) | shengjung425 | CC0 | `--len 2.0 --rank 1 --hp 150` |
| `puffin_call_3.ogg` | [Puffin sound](https://freesound.org/people/shengjung425/sounds/736425/) | shengjung425 | CC0 | `--len 2.0 --hp 150` |
| `puffin_call_4.ogg` | [Puffin sound](https://freesound.org/people/shengjung425/sounds/736425/) | shengjung425 | CC0 | `--len 2.0 --rank 1 --hp 150` |
| `seal_call_1.ogg` | [G12-28-Seal Bark.wav](https://freesound.org/people/craigsmith/sounds/437960/) | craigsmith | CC0 | `--len 2.0 --hp 100` |
| `seal_call_2.ogg` | [S01-14_Seal call and flipper claps.wav](https://freesound.org/people/craigsmith/sounds/675398/) | craigsmith | CC0 | `--len 2.0 --hp 100` |
| `seal_call_3.ogg` | [Grey seal pup wailing P1060219.wav](https://freesound.org/people/AnemoneBlondie/sounds/176282/) | AnemoneBlondie | CC0 | `--len 2.0 --hp 100` |
| `seal_call_4.ogg` | [hungry Grey Seal-Pup](https://freesound.org/people/schaarsen/sounds/662556/) | schaarsen | CC0 | `--len 2.0 --hp 100` |
| `sheep_baa_1_1.ogg` | [Ewe Shetland Sheep Baa](https://freesound.org/people/satoristudios3/sounds/692900/) | satoristudios3 | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_1_2.ogg` | [Sheep Baa](https://freesound.org/people/emilyws/sounds/414541/) | emilyws | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_1_3.ogg` | [Sheep baa](https://freesound.org/people/Chipsplease/sounds/669765/) | Chipsplease | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_1_4.ogg` | [Ewe baa](https://freesound.org/people/satoristudios3/sounds/677221/) | satoristudios3 | CC0 | `--len 1.3 --hp 120` |
| `sheep_baa_2_1.ogg` | [Sheep baaing 5 - Norwegian sheep expressing itself concisely](https://freesound.org/people/michaelperfect/sounds/710300/) | michaelperfect | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_2_2.ogg` | [sheep bleat sound](https://freesound.org/people/Garuda1982/sounds/428103/) | Garuda1982 | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_2_3.ogg` | [Sheep bleating](https://freesound.org/people/zachrau/sounds/362283/) | zachrau | CC0 | `--len 1.5 --hp 120` |
| `sheep_baa_2_4.ogg` | [sheep bleat outdoors](https://freesound.org/people/Yuval/sounds/210511/) | Yuval | CC0 | `--len 1.5 --hp 120` |
| `wings_flap_1.ogg` | [duck take off.wav](https://freesound.org/people/bruno.auzet/sounds/525085/) | bruno.auzet | CC0 | `--len 1.6 --hp 120` |
| `wings_flap_2.ogg` | [Duck Flapping Wings](https://freesound.org/people/OwennewO/sounds/719107/) | OwennewO | CC0 | `--len 1.6 --hp 120` |
| `wings_flap_3.ogg` | [Birds (Geese) Flapping into Pond.wav](https://freesound.org/people/lolamadeus/sounds/179340/) | lolamadeus | CC0 | `--len 1.6 --hp 120` |
| `wings_flap_4.ogg` | [Birds taking off fly.mp3](https://freesound.org/people/Hope-Sounds/sounds/499679/) | Hope-Sounds | CC0 | `--len 1.6 --hp 120` |
| `wolf_chorus_1.ogg` | [wolves.wav](https://freesound.org/people/Paresh/sounds/158780/) | Paresh | CC0 | `--len 8 --hp 150` |
| `wolf_chorus_2.ogg` | [Howling wolves](https://freesound.org/people/Kingcornz/sounds/378334/) | Kingcornz | CC0 | `--len 7 --hp 150` |
| `wolf_chorus_3.ogg` | [Wolfes howl howling Wolf Pack heulen](https://freesound.org/people/Borgory/sounds/651193/) | Borgory | CC0 | `--len 8 --rank 2 --hp 150` |
| `wolf_chorus_4.ogg` | [Wolves1.wav](https://freesound.org/people/Ornery/sounds/130500/) | Ornery | CC0 | `--len 8 --hp 150` |
| `wolf_growl_1.ogg` | [21_Lobo_gruñendo.wav](https://freesound.org/people/JoseAgudelo/sounds/472401/) | JoseAgudelo | CC0 | `--len 2 --hp 60` |
| `wolf_growl_2.ogg` | [Dog Growling Snarling Grumbling](https://freesound.org/people/qubodup/sounds/122183/) | qubodup | CC0 | `--len 2 --hp 60` |
| `wolf_growl_3.ogg` | [dog growls.wav](https://freesound.org/people/klangfabrik/sounds/434049/) | klangfabrik | CC0 | `--len 2 --hp 60` |
| `wolf_growl_4.ogg` | [Low dog growl](https://freesound.org/people/randbsoundbites/sounds/829986/) | randbsoundbites | CC0 | `--len 1.0 --hp 60` |
| `wolf_howl_1.ogg` | [Cooper Creek 20160313_014852 solitary wolf howl very clear.wav](https://freesound.org/people/betchkal/sounds/500646/) | betchkal | CC0 | `--len 7 --hp 150` |
| `wolf_howl_2.ogg` | [Cooper Creek 20160313_014852 solitary wolf howl very clear.wav](https://freesound.org/people/betchkal/sounds/500646/) | betchkal | CC0 | `--len 7 --rank 1 --hp 150` |
| `wolf_howl_3.ogg` | [Wolfes howl howling Wolf Pack heulen](https://freesound.org/people/Borgory/sounds/651193/) | Borgory | CC0 | `--len 6 --hp 150` |
| `wolf_howl_4.ogg` | [Wolf howl](https://freesound.org/people/NaturesTemper/sounds/398430/) | NaturesTemper | CC0 | `--len 6 --hp 150` |
| `wolf_snarl_1.ogg` | [Dog Growling Snarling Grumbling](https://freesound.org/people/qubodup/sounds/122183/) | qubodup | CC0 | `--len 0.8 --rank 1 --hp 100` |
| `wolf_snarl_2.ogg` | [Dog snarl.mp3](https://freesound.org/people/strongbot/sounds/341090/) | strongbot | CC0 | `--len 1.0 --hp 100` |
| `wolf_snarl_3.ogg` | [dog growls.wav](https://freesound.org/people/klangfabrik/sounds/434049/) | klangfabrik | CC0 | `--len 1.0 --rank 1 --hp 100` |
| `wolf_snarl_4.ogg` | [Dog snarl.mp3](https://freesound.org/people/strongbot/sounds/341090/) | strongbot | CC0 | `--len 1.0 --rank 1 --hp 100` |
| `wolf_yelp_1.ogg` | [Dog's Yelping 7](https://freesound.org/people/unfa/sounds/160478/) | unfa | CC0 | `--len 0.6 --hp 200` |
| `wolf_yelp_2.ogg` | [Barking and Yelping](https://freesound.org/people/qubodup/sounds/827541/) | qubodup | CC0 | `--len 0.6 --hp 200` |
| `wolf_yelp_3.ogg` | [Barking and Yelping](https://freesound.org/people/qubodup/sounds/827541/) | qubodup | CC0 | `--len 0.6 --rank 1 --hp 200` |
| `wolf_yelp_4.ogg` | [bark yelp dog small int.flac](https://freesound.org/people/kyles/sounds/452180/) | kyles | CC0 | `--len 0.6 --hp 200` |
<!-- END recorded clips -->

Footstep loops, cut the same way into WAV (2026-12-19):

| File | Recording (Freesound) | Author | Licence | Cut |
|---|---|---|---|---|
| `run_hooves.wav` | [horse_galloping.wav](https://freesound.org/people/telezon/sounds/368583/) | telezon | CC0 | `--len 3.6 --loop --hp 60 --denoise 0.5` |
| `walk_hooves.wav` | [R13-32-Horse in Tall Grass.wav](https://freesound.org/people/craigsmith/sounds/479704/) | craigsmith | CC0 | `--len 4.3 --loop --hp 60 --denoise 0.5` |
| `run_paws.wav` | [Dog Running Past](https://freesound.org/people/qubodup/sounds/827320/) | qubodup | CC0 | `--len 2.3 --loop --hp 80 --denoise 0.5` |
| `walk_paws.wav` | [Animal footsteps on dry leaves](https://freesound.org/people/melle_teich/sounds/628400/) | melle_teich | CC0 | `--len 4.3 --loop --hp 80 --denoise 0.5` |

Still generated by `tools/audio/make_animals.py` (numpy, no recordings), because no CC0 recording of the real call was found on Freesound (searched again 2026-12-24): `beaver_slap.wav`, `goat_snort.wav`, `hare_scream.wav` and `run_hop.wav`.
That script's voice model (glottal pulses through moving formants) and footstep rhythms are described in its header.
Badgers have no recording yet (Freesound has no CC0 badger call, only one of a badger eating), so they still borrow the boar's snort and the fox's yelp (question 1431).
The aurochs, long extinct, is voiced by recordings of cattle, its tame descendants (a Hereford bull's bellow and cows lowing; question 3444).
