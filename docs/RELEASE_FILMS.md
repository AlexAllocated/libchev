# Release shorts

Each addon owns its own show. A comedy sketch, silent tutorial, puppet show or narrated scene can use the same player. Films are opt-in from current notes or the host's welcome shortcut. Playing never marks notes as read.

## Author and review

1. Before producing assets, write `release_film/script.md` with a first line like `# ChocolateBars 1.21.0`. Include every line of dialogue, on-screen action, demonstration and ending. Start with a problem a player will recognize. Keep the joke tied to the solution.
2. Run `python3 scripts/release_film.py draft`. Share the whole draft with Chev and wait for explicit script approval. After approval, record that exact ID with `python3 scripts/release_film.py approve-script <script-id>`. A changed script needs fresh approval.
3. Run `python3 scripts/release_film.py check-script X.Y.0` for the new series before creating artwork, recording speech, spending credits or animating. Keep the draft and `release_film/script-approval.json` together in Git. Leave the installed film and its receipt in place while the new one is in production.
4. Author only the newest short in release_film/build.py. It receives a temporary output directory. See the ChocolateBars 1.21 sketch for a complete working example. Use Lua 5.1, Pillow, fontconfig and ffmpeg/ffprobe locally. The example also uses ImageMagick 7 and rsvg-convert for the artwork.
5. Run `python3 scripts/release_film.py preview` in the addon. Optionally pass `--locale deDE`. The offline renderer uses the generated Lua scene, its frame clock, sprites, captions and sound cues. It produces a shareable H.264 MP4 in .local/film-review. WoW uses the player's locale font and UI scale, so typography can vary.
6. Give Chev that exact MP4, release number and review ID. Wait for explicit approval. If edits are requested, render again and obtain a new approval. Never run approval merely because a deployment was requested.
7. After approval run `python3 scripts/release_film.py approve REVIEW_ID`. The ID binds the approved script, preview, player, generated Lua and every media byte. Only the previous managed files may be replaced. Commit ReleaseFilmData.lua, release_film/approval.json and Media/ReleaseFilm along with the sources. Keep the reviewed MP4 in the ignored review directory for Discord. The game ZIP excludes it. Approval of a film is separate from permission to publish.
8. Validate via `python3 scripts/release_film.py check 1.21.0` and normal release preflight. The receipt travels in Git to the deployment checkout. A new major/minor requires a matching approved film. Patches keep the current film. Earlier pages remain text and existing illustrations. The legacy marker is only for patches to the series already live when first adopting films.

## Host contract

Vendor with `python3 scripts/vendor.py --film-tool /path/to/addon`. Load VideoPlayer.lua, ReleaseFilm.lua and ReleaseFilmData.lua after libchev.lua. Keep the offline tool under scripts, outside the runtime. Use LibChev.ReleaseFilmLabel(version, locale) only on the latest page. On explicit play call LibChev.PlayReleaseFilm(parent, version, locale). Call LibChev.CloseReleaseFilm() on navigation. The player suspends on pause and stops on hide or completion. It owns no saved variables or global input hooks.

Use the patch notes owner's `CreateReleaseFilmPoster(parent, width, media, playIcon, launch)` to place a clickable 16:9 preview at the top of the scroll content. Pass the addon's media directory with its trailing separator and pass nil for the shared play icon in the host’s accent color. An optional sixth argument reuses a host-owned button. Call button:FitFilmPoster(width) on resize. The poster uses the atlas tile named `poster` or the opening full-screen sprite, with a duration badge. Reuse it between views. Hide it and remove its space on older pages. Check the host's restrictions before calling `PlayReleaseFilm` from `launch`.

The build writes film.json with version (X.Y.0), duration in seconds, fps (24, 30 or 60), atlas (sprite name to [left, top, width, height]), captions (locale to key/value pairs for all eleven locales) and sorted cues ([time, sound stem]). Write a power-of-two RGBA Art.tga and optional short Ogg effects into Media/ReleaseFilm. Keep total runtime bytes below 10 MiB. Use original or authorized assets.

The body of scene.lua runs in a function of (sprite, caption, t). Work in 960 by 540 coordinates from top left. Call sprite(name, centerX, centerY, width, height, opacity) in back-to-front order. Call caption(key, centerX, centerY, fontSize, maxWidth, hexRGB, opacity) for text above the sprites. Use deterministic math and no game APIs. Do not allocate per-frame collections or change settings from a scene. The player pools regions and advances the timeline only during playback.

For a voiced commercial use a single mastered Ogg cue at zero, a whole-second duration, and set `resumable` to true in film.json. The compiler makes short re-entry clips for WoW because playback cannot seek. Normal playback uses the unbroken master. Pause resumes from the start of the interrupted second and unmuting rejoins at the next second. All installed re-entry bytes count toward the same size limit and approval. Keep original session audio outside the addon.

## Shared playback

Package VideoChrome.blp next to VideoPlayer.lua. The default skin is slate with blue highlights. Use Lib.SetVideoSkin with the host's RGB palette to style the frame, controls and standard poster buttons. The approved film receipt also covers changes to the shared player code and the control atlas. Use Lib.NewVideoPlayer with a content driver for custom programming such as the QuestTogether showcase. Supply width, height, fps, duration, driver and optional host UI guards. Build once with player:Build(frame), then call player:Fit(width, height) when the host changes size. The player owns layout, input, scrubbing, playback state and the control bar. The driver implements setup, draw, advance, start, stop and volume for its content. Add captions, subtitles and pausePosition as needed. Single-mix productions have mute. For several recorded mixes set volumeLevels. Never alter global game sound settings.

Release shorts use this player automatically. For optional subtitles set hasSubtitles in film.json and honor the fourth scene argument. Keep instructional labels visible with subtitles off.

## Discord delivery

Run the check-deploy command during release preparation. For stable X.Y.0 releases, retain the approved preview.mp4 under .local/film-review/<review-id> until publication completes. Keep the upload at or below 10 MiB. Stage only that file into the isolated publisher using discord_movie with source set to the working checkout. The receiver checks the tagged player, media receipt and MP4 digest. Patches, previews and legacy series need no upload.

After validating all destinations and histories, call post_discord_movies before sending any notes. Each channel gets the approved cut once. Use the same bot and channel allowlist as the localized notes. Verify Discord returned the correct attachment and read it back. On interruption resume the same deployment. The release log lists confirmed message IDs and the digest prefix. Investigate conflicting history before retrying. Never send a late film after the notes or publish a review automatically.
