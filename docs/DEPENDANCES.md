# Dépendances natives et licences Temhalo

L'option initiale d'embarquer MediaMTX et FFmpeg est remplacée par une acquisition directe depuis le miroir permanent `native-tools` de Temhalo (puis les releases officielles), au premier démarrage du relais. Le ZIP portable inclut .NET 8 et WinUI, mais aucun binaire de ces deux outils média. Les URL et SHA-256 restent fixés ; les fichiers amont et leurs notices sont conservés sans modification dans le cache utilisateur. Les lancements suivants peuvent utiliser ce cache hors ligne. Ce choix est documenté dans [l'étape 6](ETAPE-6.md).

En développement, `tools/native/Get-NativeTools.ps1` acquiert ces fichiers dans `artifacts/`. Ce téléchargement préalable permet de compiler et vérifier le poste sans construire immédiatement un installeur. Les URL ne suivent pas `latest` et les empreintes sont conservées dans le manifeste versionné.

Depuis la **0.7.0-preview.12**, chaque outil liste plusieurs sources (`Urls`) essayées dans l'ordre : d'abord le miroir permanent de Temhalo (release GitHub `native-tools` du dépôt, jamais supprimée), puis la release amont. L'empreinte SHA-256 identifie l'archive : une source absente ou altérée est ignorée au profit de la suivante. `tools/Publish-NativeMirror.ps1` copie les archives verrouillées dans ce miroir avant chaque publication (job `release` de la CI) et refuse de publier si aucune source ne les fournit plus. Pour changer de build, mettre à jour `Version`, `ArchiveName`, `ArchiveRoot`, `Sha256` et les deux URL ; le miroir est complété à la publication suivante.

## MediaMTX

Version : **1.21.2**, archive officielle Windows amd64 du projet bluenviron/mediamtx. Licence : **MIT**. L'archive extraite conserve `LICENSE` et la configuration amont. Temhalo emploie sa propre configuration dans `config/mediamtx.yml`.

Conserver la notice de copyright et le texte de licence dans les redistributions. Sources : [release](https://github.com/bluenviron/mediamtx/releases/tag/v1.21.2), [licence](https://github.com/bluenviron/mediamtx/blob/v1.21.2/LICENSE).

## FFmpeg

Version vérifiée : **n8.1.3-36-ge22a4510c9-20261119**, branche 8.1, archive FFmpeg-Builds (ex-BtbN) datée `autobuild-2026-11-19-12-39`. Le fournisseur supprime ses autobuilds après quelques semaines : l'archive exacte est conservée dans le miroir `native-tools` de Temhalo. Le projet FFmpeg publie son code source et référence des fournisseurs de builds Windows, dont BtbN, depuis sa [page de téléchargement](https://ffmpeg.org/download.html).

La build choisie est **LGPL-3.0-or-later** : elle active `--enable-version3`, n'active ni `--enable-gpl` ni `--enable-nonfree`, et annonce la LGPL version 3 ou ultérieure avec `ffmpeg -L`. Elle utilise des DLL partagées. Garder le contenu installé nécessaire, en particulier les DLL adjacentes à `bin/ffmpeg.exe`, et sa notice `LICENSE.txt`.

Le passthrough H.264/AAC ne nécessite pas libx264 ni libx265 : les flux sont encodés dans OBS. Une future stratégie de réencodage devra réexaminer les options et licences de la build choisie.

À l'étape de distribution, préparer les notices, les textes de licence, les informations de build et l'accès aux sources correspondantes de FFmpeg et de ses bibliothèques, selon les exigences applicables. Le seul lien vers une archive binaire ne fournit pas les sources correspondantes. Conserver aussi les recettes de compilation et les références des dépendances. Le téléchargement préalable ou l'exécution par processus séparé ne supprime pas ces obligations. Voir les [considérations officielles FFmpeg](https://ffmpeg.org/legal.html), les [recettes de la build verrouillée](https://github.com/FFmpeg-Builds/FFmpeg-Builds/tree/autobuild-2026-11-19-12-39) et les [sources FFmpeg correspondantes](https://github.com/FFmpeg/FFmpeg/tree/e22a4510c9).

Le package collecte les licences, notices et métadonnées des composants NuGet et runtimes qu'il fournit, dans `Licenses/`. Il conserve aussi les licences des fontes. Les outils média sont acquis directement en amont ; une future variante qui les embarque demandera le dossier de sources correspondant décrit ci-dessus. Le code propre de Temhalo est sous licence MIT ; voir `LICENSE` à la racine. Les licences des dépendances restent distinctes.

## .NET et interface

L'application desktop (`Temhalo.App` et `Temhalo.Infrastructure.Windows`) s'appuie uniquement sur le runtime **.NET 8** et **Windows App SDK** : le retour OAuth local utilise un listener TCP loopback léger et le plugin Stream Deck communique par *named pipe* Windows, sans dépendance `Microsoft.AspNetCore.App`. Seul le service serveur optionnel `services/Temhalo.AccountBroker` (et ses tests d'intégration) utilise ASP.NET Core 8. Le package portable et l'installeur incluent .NET 8 et Windows App SDK ; aucun CDN ni package payant.

Les packages NuGet sont déclarés et verrouillés, avec leurs propres licences et notices. Le développement utilise un outillage gratuit ; la compilation en ligne de commande n'exige pas l'achat de Visual Studio. Pour un IDE, employer une édition dont les conditions correspondent à l'usage prévu.

Les polices Space Grotesk, Inter et JetBrains Mono conservent leurs notices OFL dans `assets/brand/fonts/licenses/`. Les fontes complètes servent de sources ; les sous-ensembles WOFF2 sont destinés à la maquette hors ligne. La bibliothèque Core ne dépend d'aucun package de traitement vidéo payant.
