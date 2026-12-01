# Video@NAS for Apple TV

<p align="center">
  <img src="https://stephan-stumpf.de/assets/video-nas/brandmark.png" alt="Video@NAS logo featuring a NAS, filmstrip, and play symbol" width="400">
</p>

## App Preview

Three views: **movie gallery**, **folder browser**, and **movie details**.

[![Video@NAS design previews showing the movie gallery, folder browser, and movie details](https://stephan-stumpf.de/assets/video-nas/ansichten.png)](https://stephan-stumpf.de/assets/video-nas/ansichten.png)

*Design previews from the [Video@NAS website](https://stephan-stumpf.de/video-nas/index.html). Actual app appearance may differ.*

## Overview

Browse and play your NAS video collection on Apple TV. Video@NAS combines an SMB library, movie and TV metadata, artwork, and playback in a German-language SwiftUI interface.

- **Browse your collection:** All Movies, Folders, title search, and native Apple TV navigation.
- **Connect to your NAS:** SMB2/3 access with full library synchronization and quick folder checks.
- **Enrich your library:** TMDB matching, artwork, and editable metadata.
- **Play and resume:** Apple/FFmpeg playback, Continue Watching, and audio/subtitle selection.
- **Keep videos intact:** Metadata is stored separately from your original video files.

## Feature Details

| Feature | Details |
| --- | --- |
| Library browsing | Browse all movies or individual folders, search by title, and return to unfinished videos through Continue Watching. |
| NAS connectivity | Connect to an SMB2/3 share using NAS credentials or guest access, with an optional starting folder. |
| Library synchronization | Scan the full library recursively or check a folder's immediate contents when opening it. |
| Movie and TV information | Match movies and recognized TV episodes to TMDB manually or with optional automatic matching. Requires your own TMDB API Read Access Token. |
| Editable metadata | Edit titles, year, genre, and descriptions. Manual entries take precedence over online values. |
| Artwork | Use TMDB artwork, images from the NAS, or a manually selected video frame. |
| Playback | Use Apple or FFmpeg playback through a shared interface, resume playback, and select available audio and subtitle tracks. Format support depends on the container, codec, and player. |
| Storage | Store metadata and artwork on the NAS, with a local SQLite catalog, image cache, and playback positions on Apple TV. Original videos remain unchanged. |
| Metadata cleanup | Clean up orphaned NAS metadata after verified directory scans. Video files themselves are not deleted. See the Build 53 behavior below for scope and limitations. |
| Credential storage | Store the NAS password and TMDB token in the Keychain. |

The app does not include NAS transcoding and does not continue running in the background after it is closed. The interface and bundled user guide are in German; this document is in English.

---

---

# Video@NAS — Version 1.0 · Build 53

## Automatic folder synchronization with metadata cleanup

When a folder is opened after the ten-second cooldown, only its direct SMB listing is read in full. New videos appear immediately, and missing NAS/TMDB metadata is added in the background with priority. Deleted videos are removed from the local catalog. The same background queue then uses the existing cleanup routine to remove orphaned NAS metadata, images, and revisions belonging exclusively to this folder. Subfolders remain untouched. There is no manual folder-scan menu.

If the directory listing fails or is incomplete, no movies are removed and no cleanup is scheduled. Immediately before deletion, cleanup checks again that the video is absent; unknown files and unrelated records remain protected. Network errors during cleanup can leave a partial cleanup, which is retried the next time the folder is opened. This is not an atomic NAS transaction. Existing manual entries and the metadata format remain unchanged.

Synchronization and cleanup in Settings both use the full recursive cleanup. The folder queue is paused during Settings synchronization, configuration, or editor actions. Old folder snapshots are discarded after a successful full synchronization.

Xcode compilation and Apple TV/NAS testing are still pending.

# Video@NAS — Version 1.0 · Build 53

## Separate folder scanning and Settings synchronization

Opening a folder reads only its direct file listing. After a successful read, missing movies are hidden only from the current folder view. Their local catalog records and all NAS metadata are retained. If an error occurs, the previous display remains. Newly discovered videos are added immediately; new and missing metadata is then filled in with priority. No new persistent metadata fields are introduced.

Settings: “Bibliothek abgleichen” (Synchronize Library) recursively updates the entire catalog and removes movies that no longer exist from the local catalog without deleting NAS metadata. “Cleanup Metadaten” (Clean Up Metadata) performs the full synchronization and then deletes safely verified orphaned NAS records and their images. Switching folders does not trigger a full synchronization or cleanup.

Successful folder listings are remembered only during the current app session (minimum interval: 10 seconds). “Alle Filme” (All Movies) may continue to display removed entries until a full synchronization. Existing data is not automatically transferred when files are renamed. macOS/Xcode and device testing are still pending.

# Video@NAS — Version 1.0 · Build 53

## New in Build 53: selective folder scanning

Only the “Ordner” (Folders) view reads a directory's direct SMB entries when it is opened. New paths appear before TMDB and image requests; existing entries, metadata, and playback positions are retained. Newly discovered subfolders can be opened immediately. Switching folders does not perform a recursive search. Successfully checked folders are checked again no sooner than ten seconds later.

A single asynchronous queue fills in missing NAS metadata and, when automatic matching is enabled, TMDB data for new files. The most recently opened folder takes priority over queued entries; requests already in progress are allowed to finish. There is no persistent first-seen field and no schema change. The quick scan does not read new video contents. If a file is still growing, automatic matching is deferred (reopen the folder after copying finishes). Errors preserve the catalog and are reported in the status/synchronization report.

Full synchronization and cleanup from Settings keep their previous workflow. Before a full scan, configuration change, or metadata edit, ongoing automatic metadata updates are canceled and awaited. There is no OS background execution while the app is closed.

Validation limits: Xcode and the Apple TV SDK are unavailable here; compilation and SMB/focus/playback testing on the device are required.

## Build 50: bottom status line removed

The status-message text below the gallery has been removed. The status indicator and text at the top, progress displays, and synchronization report remain.

Still images: the 45-second startup watchdog ends as soon as the preview is ready. An intentionally paused preview is not treated as a failed movie start. The separate seek timeout remains active.

An Apple TV app by Stephan Stumpf, created in 2026. A German-language SwiftUI interface with a thumbnail gallery and movie details, recursive SMB access, and editable movie information. The design follows the approved mockups; interaction uses native tvOS focus and text-entry features.

## New in Build 49: still-image focus after time jumps

Directional commands are handled by each button, starting from the button that triggered the command rather than a focus state that tvOS may already have changed. This prevents a left/right command from being applied again to the next button. Play/Pause remains directly reachable from both skip buttons without going through the timeline. The existing explicit routes to Cancel/Use Image remain.

Synchronize remains removed from the main screen; the NAS status indicator and text from Build 47 are included. Cleanup and synchronization are accessible through Settings. Project checks are possible here; simulator and Apple TV focus tests require Xcode.

## New in Build 48: move right from the grid to the menu

In All Movies, Folders, and Continue Watching, pressing Right on the rightmost movie tile in a row moves to the active main-menu item. This also applies to the last tile of an incomplete row and to filtered search results. Normal rightward navigation is retained within a complete row.

## New in Build 47: main screen without a synchronization button

The Synchronize/Cancel button has been removed from the main screen. Settings → Maintain Library → “Cleanup Metadaten” still performs the full scan. The synchronization report remains readable. The status display uses color and text: green for a confirmed NAS connection, yellow/orange for processing, missing setup, or an unverified connection, and red for a reported error. This does not add background connection checks. The detailed status text remains visible at the bottom.

## New in Build 46: three-column gallery and floating movie information

All Movies and Continue Watching use the available space for three thumbnail columns. Folders retains the folder navigation on the left and also displays three columns on the right. Only pressing OK on a movie tile opens the compact floating window based on variant A: image on the left, information and Play/Resume plus Edit Details on the right. Back closes the window and returns focus to the movie tile. The background is locked while the window is open, and the scroll view retains its identity.

Playback startup: an already presented player blocks further starts. FFmpeg delegate callbacks explicitly switch to MainActor before UI changes; error handling and decoder teardown take place outside the native delegate call stack. Callbacks from old players are ignored based on player identity. Apple and FFmpeg remain selectable. Without a crash report, the cause of the rare termination is unconfirmed; these safeguards do not prove a complete fix.

Still-image selection covers five minutes (300 seconds), or the full duration of shorter videos. The approved movie-archive branding with “Deine Filme. Dein NAS. Dein Kino.” (“Your movies. Your NAS. Your cinema.”) is included.

Validation status: syntax and structure checks; no macOS/Xcode, so no SDK compilation, signing, or Apple TV acceptance testing in this environment. Create the release archive locally with `bash Scripts/build-release.sh`.

## New in Build 45: focus in still-image selection

Down moves from Back and Play/Pause to Cancel, and from Forward to Use Image. If Use Image is disabled, the route leads to Cancel. Up moves from the actions back to the corresponding skip button and from playback controls to the timeline. Left/Right explicitly switches between actions or playback buttons. If the focused Use Image action becomes disabled, Cancel receives focus. Controls and positioning remain unchanged.

Release archive: `Build/VideoAtNAS-Build45.xcarchive`. Extract the complete project, open it, and build with Xcode. Focus routes have been checked in code; simulator and Apple TV acceptance tests are still pending.

## Version 1.0 · Release · Build 44

Release dated November 13, 2026, based on Build 43. Version 1.0 and sequential build number 44 are set consistently in Debug/Release, Info.plist resolution, the About view, Help, and build scripts. No additional feature changes compared with Build 43.

Included: recursive NAS library, folder navigation, TMDB search with six scored results and TV-series recognition, editable NAS metadata and images, metadata cleanup, Apple/FFmpeg playback, manual still-image selection, and simplified icon controls with automatic hiding.

To create the signed release archive on the Mac:

```bash
bash Scripts/build-release.sh
```

The script checks dependencies, runs Swift tests, and archives the Release configuration for tvOS using team VB36H697U7. Output: `Build/VideoAtNAS-Build44.xcarchive`; log: `Build/Build44-release.log`. Package versions remain pinned; the Metal toolchain and a complete FFmpegKit download are required. The ZIP contains the Xcode source project, not a precompiled or signed archive. Version 1.0 is the requested release designation; it does not replace device acceptance testing. No public distribution has been performed.

## New in Build 43: automatic hiding independent of focus

Once the player is ready, playback controls hide after eight seconds without input, including while paused and regardless of the focused button. Active time selection and open playback options prevent hiding. The More menu opens a separate options dialog whose presentation state is explicitly tracked. Closing it restarts the eight-second interval and returns focus to the More button. A directional button/OK shows the controls again. Still-image controls remain visible. Error dialogs are not hidden automatically.

## New in Build 42: simplified controls and faster still-image navigation

Movie playback and still-image selection use the same three icon buttons: back, Play/Pause, forward. One press skips 10 seconds; a second within 0.5 seconds extends the combined target to a total of 60 seconds; further rapid inputs add 60 seconds each. A single seek is performed only after the input sequence ends. Press-and-hold is not implemented as a separate gesture. The directly focusable timeline selects targets in 30-second steps; OK confirms, Up/Down discards. The movie view groups audio tracks, subtitles, and the library in the More menu.

The still-image preview starts paused. Pause also responds while an image request is running. FFmpeg uses fast rather than frame-accurate seeking and accepts the first fresh decoded frame; the actual frame time is displayed and saved. Target time and frame time may therefore differ. Apple generates the image directly, without first seeking the player as well, with a tolerance of 0.5 seconds. When playback starts, the decoder is moved once to the visible frame position if needed. Session isolation and image checks remain.

Project checks are possible here; speed, pause behavior, and focus must be tested with Apple/FFmpeg on the NAS and Apple TV. No device archive compiled on macOS is included.

## New in Build 41: metadata cleanup

Under Settings → Maintain Library, **Cleanup Metadaten** starts a full recursive synchronization using the saved NAS configuration. New videos are added; existing automatic TMDB matching still applies. Save NAS setting changes beforehand. Progress, results, and cancellation are available while the operation runs.

NAS metadata is checked only after a complete, strict scan and successful saving of the local catalog. A candidate must belong to the current library and scanned video area, have a matching path hash, and contain only known revisions/images. All revisions are checked before the first deletion. Directory-access or JSON-validation errors abort the operation. Unknown files, files currently being written, hidden/out-of-scope videos, and unrelated libraries are retained. Active metadata references to images protect those images from cleanup.

For orphaned entries, successful directory listings are used to verify that the video is absent, and this is checked again immediately before deletion. Changed metadata directories are skipped. Revisions and associated images are deleted, followed only by the empty directory, never recursively. Video files are not deleted. Cleanup does not transfer information after a rename. Normal synchronization continues to leave NAS metadata undeleted.

An error/cancellation during deletion may occur after individual files have already been removed; the result states the last progress and the interruption. There is no atomic NAS transaction or cross-library write lock; where possible, run cleanup without simultaneous editing on other devices. The already fully updated catalog is retained.

## New in Build 40: folder gallery without old scroll state

Switching the folder or main view gives the movie scroll view a new identity. This prevents the previous folder's scroll position and lazy grid from being reused. Selection and image updates within the same folder do not reset the scroll position. The gallery receives an explicitly available width/height. The first movie selection is determined directly from the destination folder; focus notifications for movies outside the current result list are ignored. Returning to the parent folder still returns to the previously opened subfolder.

Apple TV testing is still required: scroll far down in a long folder, then open a short folder such as Monty Python; repeatedly navigate back/forward and switch between All Movies/Folders. The project has been structurally checked here; no device archive compiled on macOS is included.

## New in Build 39: match TV series by season and episode

Filename prefixes S01E01, S01-E01, and S01 - E01 are detected before numbering is cleaned up. Season-only folders (S01, Staffel 1, Season 1) are skipped; the next informative parent folder supplies the series name. A conflicting season number in the folder lowers the score and prevents automatic matching. File paths remain unchanged.

Example: `/Games of Thrones/Staffel 1/s01e01 - der Winter naht.mkv` searches TMDB `search/tv` for **Games of Thrones**. Episode S01E01 is checked for the candidates using `tv/{id}/season/1/episode/1`. Series-title similarity contributes 65%, and the German episode title 35%. Automatic acceptance requires at least 90% series similarity (or an exact title), at least 90% episode-title similarity, an existing episode, no numbering/folder conflicts, and a lead of at least eight points. Without an episode title, confirmation remains manual. A matching result is saved as **Game of Thrones – S01E01 – Der Winter naht**.

Manual series searches still show up to six scored cards in two columns and three rows; each card gives the season/episode and the episode title found. The first results page is initially ranked by series similarity; up to six candidates are checked for the specific episode. Automatic matching checks at most 20 series candidates; more candidates require manual narrowing. Authentication, network, and data errors are not treated as a missing episode. The episode year comes from its air date and is not confused with the series' start year.

NAS records additionally store optional `tmdbEpisode` (season/episode); `tmdbID` then contains the series ID. Old movie records remain readable. Image repair uses the episode endpoint for series. Existing matches and manual entries continue to be preserved during automatic scanning. The still-image session safeguards from Build 38 remain included. Xcode compilation and Apple TV device testing are not possible here.

## New in Build 37: correct video surface for each still-image session

When a SwiftUI view updates, the FFmpeg video surface now replaces the native player view instead of continuing to display the previously used view. Movie editors are separated by video path; each opening of still-image selection gets a new session identity. Apple preview URLs are unique per asset. A session may prepare only one video and return a still image only for that video. Image caches and loading jobs remain scoped to the session.

Device testing is still required: open video A, cancel/accept a still image, then open video B; repeat with Apple, FFmpeg, and Automatic, as well as identical filenames in different folders. macOS/Xcode are unavailable here.

## New in Build 36: still-image seeks remain paused

Every position change in still-image mode sets the playback intent directly in the shared player to Pause, including rejected or overlapping requests. Pause is set again on completion. Only an explicit Play resumes the preview. This applies to Apple and FFmpeg. The existing pause when pressing the ±5-second buttons is also retained.

## New in Build 35: still-image selection without one-second skips

The −1 s and +1 s buttons have been completely removed from still-image selection. The remaining buttons are −5 s, Play / Pause, and +5 s. The 120-second limit and optimizations from Build 34 remain.

## New in Build 34: usable still-image selection

Skip buttons remain focusable while loading. Rapid inputs are collected for 350 ms and processed by exactly one worker toward the latest target. The previous image stays visible during this time; a short status line replaces the recurring loading indicator. Use Image remains disabled until the matching new image is ready. The twelve most recently loaded still images are held in memory per session. Play/Pause still waits for the current operation; Cancel is available at any time.

FFmpeg clears the old output image before rather than after seeking. This prevents a newly decoded image from being discarded afterward. Apple still images are generated at a maximum of 1280 × 720 pixels. NAS/decoder delays may still occur; this change does not guarantee a particular loading time. Device testing with the affected files is still pending.

The six scored TMDB results in two columns and three rows remain included.

## New in Build 33: score TMDB results

Manual search and automatic synchronization now score title similarity rather than relying solely on identical titles. German and original titles are compared, including Unicode/umlaut processing and the existing search suggestions from filenames and parent folders. Word overlap and edit distance produce a title score. A matching year raises the score; a different year lowers it. Digits and Roman sequel numbers II–X are checked separately. The search request still has no year filter.

Manual selection shows the six highest-scoring results from the first TMDB results page in two columns and three rows. Each card gives a local relevance score from 0 to 100 and its reasons. These scores are neither a probability nor the TMDB audience rating. Ties retain TMDB order; results remain manually selectable even when the year differs.

Exact titles are accepted automatically only when the match is unambiguous. A fuzzy match additionally requires a matching year, at least 94% internal title similarity, a title at least twelve characters long, and a lead of at least eight relevance points. Different years or sequel numbers are never accepted automatically. Without a year, fuzzy matches remain pending confirmation. Existing NAS matches and manual changes are not rescored or overwritten.

The existing Apple/FFmpeg still-image integration, 120-second limit, and six TMDB cards remain included. Automatic mode uses the same engine selection as playback; the FFmpeg still-image preview remains silent. This version adds movie-result scoring; it does not include a dedicated TMDB series/episode endpoint.

## New in Build 32: consistent Unicode search text for TMDB

All TMDB search requests are normalized to Unicode NFC immediately before URL creation. Decomposed umlauts such as U plus a combining diaeresis are transmitted in the same form as a newly entered Ü. Invisible formatting characters (including BOM, Zero Width Space, and Soft Hyphen) are removed, special whitespace/control characters are converted to ordinary spaces, and repeated spaces are collapsed. Manual search and automatic recognition use the same processing. Title comparison also normalizes Unicode before replacing umlauts.

The cleaned original title is searched first. Only if the response is empty is an additional search made with ä/ö/ü/ß replaced by ae/oe/ue/ss. Successful original results retain their order; network/access errors are not treated as “no results.” Original filenames and saved titles remain unchanged. Manually entered ASCII text is not converted back into presumed umlauts.

Without the specific problematic search text, the Unicode/formatting characters involved in the reported case are unconfirmed. The correction addresses these differences; offline regression tests for decomposed Ü, invisible characters, whitespace, and ASCII fallback are included and must be run on the Mac.

## New in Build 31: silent FFmpeg still-image preview and bounded NAS read cache

The FFmpeg still-image preview no longer initializes an audio track. This eliminates audio decoding, its bounded queues, and audio-buffer conditions during image searches. Play/Pause in this preview is intentionally silent; normal movie playback and its audio tracks remain unchanged. Apple previews are unchanged.

Only FFmpeg still-image sessions retain previously read NAS blocks in a byte-bounded LRU cache (8 MiB, blocks up to 256 KiB). Repeated accesses to the container index or nearby video regions therefore do not have to read them from the NAS again. The cache belongs to the session and is not written to disk. Normal movie access retains its previous single read buffer. No complete movie is downloaded.

After a successful still-image seek, the Xcode console logs the player, target position, and separate times for seeking, image generation, and the total operation under “Standbild [...]”. This allows device measurements if delays remain. The spinner continues to indicate actual work rather than simply being hidden. Accurate decoding and NAS latency may still take time; no measured speed improvement is claimed without device testing.

## New in Build 30: focus when navigating up the folder tree

Parent Folder remembers the subfolder just left. In the parent view, that entry is scrolled into view if necessary and focused again instead of always selecting the first folder. This applies to every upward step, including deeply nested directories. If the entry has disappeared, focus falls back to the first available folder or movie as before. New downward navigation resets the return target. Stale focus requests are discarded during rapid navigation.

## New in Build 29: faster FFmpeg still-image search and one loading indicator

The search for a newly decoded FFmpeg image is no longer limited to ten checks per second; it checks again after no more than approximately 16 milliseconds. The overall timeout remains 15 seconds, measured with a monotonic clock; the higher check rate does not shorten it. In particular, already decoded intermediate frames can be processed more quickly.

Only the FFmpeg still-image preview uses a smaller preferred forward buffer of 0.25 seconds and a maximum time-based buffer of two seconds. Movie playback retains three and 15 seconds respectively. A fresh image near the target is still checked and its actual relative time saved. Accurate decoding, keyframe spacing, and NAS access times may still cause delays; measured acceleration on the device cannot be guaranteed here.

Instead of two simultaneous spinners, there is one loading indicator below the image. The last visible image remains visible while loading but is not accepted as the newly selected image. Controls remain locked against overlapping seeks until completion.

## New in Build 28: FFmpeg still image after seeking

Still-image validation now converts FFmpeg presentation times to the same relative movie time used by the time display. Containers with a nonzero start time (particularly MPEG/TS) should therefore no longer reject a valid image solely because of the PTS offset. The accurate-seek filter in the included KSPlayer version now also compares absolute frame times with an absolute target (movie target plus container start). Normal movie playback retains keyframe seeking.

After a successful decoder seek, the old image buffer is cleared and its timestamp invalidated. Acceptance still waits for a newly decoded image near the target; an old image is not accepted as success. The actual image time is saved relative to the movie's beginning. The 120-second limit, series/movie matching, and NAS editor baseline from Build 27 remain.

The screenshot symptom has been identified, and the timeline correction has been checked in code. The specific file and NAS connection are unavailable here, so a successful test with the reported video cannot be guaranteed. macOS/Xcode are unavailable here.

## New in Build 27: current NAS state and complete filename

For a file-based search suggestion, “Aus:” (From) now shows the original filename including its extension, for example `Alpha (ger) 2018.mkv`. If the search suggestion comes from a folder, its actual name is retained.

Before the first input, Edit Details loads the current metadata record directly from the NAS. This state forms the fixed comparison baseline for editing. An old local gallery catalog is no longer used for this purpose. Title, TMDB match, and image source are initialized from this state. An earlier canceled synchronization or changes on another device before opening therefore no longer require a full resynchronization.

Input fields, image selection, and Save are disabled until reading succeeds. After a read error, use Reload NAS Data or close the editor. A supposedly empty record is not used to overwrite data. Returning from TMDB search, still-image selection, or image selection does not reload the comparison baseline; the draft is retained. Save still checks whether another NAS revision has appeared since opening and blocks the operation without overwriting if so.

The change addresses the stale editor baseline; without access to the affected NAS, it is not possible to confirm that this was the only cause of the reported message. The date correction alone in Build 26 was insufficient. Still-image selection with a player choice and six TMDB results remain included.

## New in Build 26: still images with player selection, six TMDB results, and revision checks

On opening, the still-image preview uses the saved player selection. Apple always uses AVFoundation; FFmpeg uses KSMEPlayer even for MP4. Automatic uses the same container selection and the same one-time fallback on Apple startup errors as movie playback. The player does not change during an active preview. The active player is shown in the preview image. The first 120 seconds remain selectable; movie resume positions are neither used nor changed.

Seeking pauses playback and displays a newly decoded image. For FFmpeg, accurate seeks are requested and the frame counter and actual presentation time checked: an old image must not be accepted after seeking. If no suitable new image arrives within 15 seconds, an error appears. The visible still image and its timestamp are accepted; only Save in the editor writes them to the NAS. Frame accuracy, HDR color reproduction, and supported formats must be checked on the device. Closing cancels requests and releases the player and SMB access.

Manual TMDB search shows up to six results in two columns and three rows. Up/Down stays within the current column; Left/Right moves within the row. At the top/bottom edges, navigation moves to the search field/search button or Back. Fewer than six results are possible.

New NAS metadata records receive a unique revision identifier. Conflict checking still checks all contents but uses the revision instead of exact Date equality for new records. Old records remain readable and accept timestamp differences of up to one microsecond only when all other contents are identical. Save returns the record decoded from the written JSON data. New, changed, or deleted revisions from elsewhere still constitute conflicts. This is not a server-side atomic lock against devices writing simultaneously.

macOS/Xcode are unavailable here. A checked source project is supplied, not a compiled or signed device archive. The separately reported AMSMB2 import error remains undiagnosed without a new complete build log.

## New in Build 38: one still-image session per opening

Pressing the button gives still-image selection its own session object with an immutable video file and its own preview/player instance. The dialog is presented through this object instead of a Boolean switch with a separately managed UUID. Use Image accepts only the still-active session for the same video path. The preview shows the full NAS path for verification. FFmpeg receives a unique media identity containing the full path; on closing, the old native video surface is hidden, removed, and cleared before the decoder shuts down. The image cache remains limited to this one opening.

The repeated report from Build 37 could not be reproduced here without an Apple TV. This change removes reusable dialog state; a confirmed device fix is still pending. To test, open and close A, open B, then open A again; also cancel during loading and use identically named files in different folders. The path, visible content, and saved image must match in each case.

## New in Build 25: valid framework IDs and approved icon

The embedded FFmpeg framework `libshaderc_combined.framework` supplies an invalid bundle ID containing underscores. A final app build phase checks all embedded framework IDs. Only known `com.kintan.ksplayer.*` IDs containing underscores are corrected to hyphens in the embedded copy. The modified framework is then re-signed using the current build identity and its signature verified. Ad hoc signing is possible in the simulator. Unknown invalid IDs, ID collisions, or signing errors abort the build with an error message. Package downloads, framework names, and Swift imports are unchanged. The phase runs for Debug and Release; the app target requires User Script Sandboxing to be disabled for it. Both SMB targets retain their previous settings.

The icon uploaded on November 13, 2026 is now the definitive reference for the app icon, Top Shelf, and in-app logo. It replaces the previous variants. The original is at `Design/AppIcon-approved.jpg`.

Extract the complete ZIP into a new folder, open the project, choose **Product → Clean Build Folder**, and rebuild. The Metal toolchain and FFmpeg package download are still required. The actual Xcode/Apple TV run cannot be tested in this environment.

## New in Build 24: simulator architecture and NAS Play icon

In the supplied build log, KSPlayer was successfully built for arm64; the app also requested x86_64. The missing module was therefore an architecture conflict, not a missing download. Debug now explicitly uses `ONLY_ACTIVE_ARCH = YES`; Release retains `NO`. The simulator script specifies the host architecture for the entire build, including Swift packages. No architecture is excluded across the board. Metal had already compiled successfully in the log.

The app icon now uses the approved “02 NAS Play” design. The additional blue variants are proposals and will be adopted only after selection.

Extract the complete project into a new folder, open it, and run **Product → Clean Build Folder** once. Select a specific Apple TV simulator or the physical Apple TV to run it. macOS/Xcode are unavailable here; the correction has been structurally checked but not yet compiled for the device.

## New in Build 23: Apple and FFmpeg with shared controls

Choose under **Einstellungen → Wiedergabe → Player** (Settings → Playback → Player):

| Selection | Behavior |
| --- | --- |
| Automatisch (Automatic, default) | Try Apple first for MP4/M4V/MOV; use FFmpeg directly for other containers. On an Apple startup error (including an undecodable audio track), fall back to FFmpeg once. |
| Apple | Always use AVPlayer. Show an error for incompatibility; do not switch silently. |
| FFmpeg | Always use KSMEPlayer from KSPlayer, including for MP4. No fallback to Apple. |

The selection is saved immediately in UserDefaults on this Apple TV and survives a restart. It is independent of NAS settings and applies to the next movie opened. There is no automatic engine switch during actual playback. An error during a running movie is displayed. The active player appears at the top right and in the playback report.

Both players share the same interface: Play/Pause, ±10/±60 seconds, timeline, audio tracks, and embedded subtitles. On **Timeline**, use Left/Right to adjust the target in 10-second steps and OK to confirm; only then is a seek requested. Up/Down discards the target. Further seeks are disabled while a seek is in progress. The FFmpeg path uses fast keyframe seeks, not a guaranteed frame-accurate position. Controls hide after eight seconds while Play/Pause is focused; a directional button or OK shows them again. The Play/Pause button acts directly. Back first hides the controls; another press closes the movie.

Shared SMB access reads only required ranges (maximum 256 KiB per request). FFmpeg receives its own seekable AVIO data access with a 256-KiB read cache; Apple continues to use an AVAssetResourceLoader. There is no complete download, local HTTP server, or credential in media URLs. Closing cancels read requests. FFmpeg reads have a 35-second timeout, player startup 45 seconds, and seeks 35 seconds. Preferred forward buffer: Apple 15 seconds, FFmpeg 3 seconds with a maximum time-based buffer of 15 seconds; this is not a hard limit on total app memory.

**Dependencies:** KSPlayer 2.3.4 is supplied as source; FFmpegKit 6.1.3 is pinned exactly. These versions belong together; do not update indiscriminately to the current main branch. On first opening/building, Xcode downloads the FFmpegKit repository including XCFrameworks from the internet. The download can be large. `Package.resolved` records the version and commit. AMSMB2 remains integrated as a native embedded framework; the earlier framework-loading fix remains. All native targets use team **VB36H697U7**.

FFmpeg integration extends **movie playback**. Since Build 26, still-image selection also follows the player setting, with a maximum of 120 seconds. TMDB, recursive scanning, and NAS metadata storage remain. HDR/Dolby Vision, multichannel audio, complex ASS subtitles, and seeking behavior must be tested per device/file. Simple subtitle text and bitmap subtitles are displayed; the custom text rendering does not reproduce a full ASS layout.

**Validation status:** syntax, project, and package-structure checks are performed here. tvOS compilation, loading FFmpeg binaries, and tests on an Apple TV require macOS/Xcode and have not been performed here. This is an Xcode source project, not an already signed device archive. See `VALIDATION.md` for the specific checks.

## From Build 22: SMB playback using file ranges and audio diagnostics

Playback no longer downloads an entire video file. AVFoundation receives requested SMB file ranges through the resource loader in blocks of at most 256 KiB. Container indexes at the end of the file are also accessible. Seeking triggers new range requests; leaving cancels pending requests and releases the player.

The player receives a preferred forward buffer of 20 seconds. AVFoundation controls the required range requests and their cancellation, including during seeking; the loader does not enforce a fixed preloading limit. This is not a guaranteed byte or memory limit; the container, bitrate, and AVFoundation influence the actual buffer. The previous full-download path has been removed. Old Playback cache files are no longer used in this version.

Each playback start creates an audio report with the file path, detected audio tracks, codec identifier, and playability reported by AVFoundation. After returning to the gallery, select **Tonbericht der letzten Wiedergabe** (Audio Report for Last Playback) in a movie tile's context menu. The report always concerns the most recently started file and also appears in the Xcode console. The app does not mute audio or set volume to zero; it contains no additional audio decoders. Specific diagnosis requires the report for an affected file and a comparison with a working file.

Still-image selection (120 seconds), image-memory limits, editor safeguards, and the framework-loading fix remain included. Syntax and structure checks are possible here; Xcode compilation, NAS streaming, start/resume, extended pauses, forward/backward seeking, end of file, network interruption, and repeated closing/opening must be tested on Apple TV. Codec support remains that of AVPlayer; no additional MKV/AVI decoders are included.

## From Build 21: editing stability and a two-minute still-image preview

Images are reduced to a maximum edge length of 1280 pixels before decoding. An image cache limited to 24 MB / 24 entries, which the system may discard, prevents repeated loading on every editor update. The editor holds only its current preview image. NAS and TMDB images are also reduced before JPEG conversion.

Text input and the focus hierarchy remain active during online requests; competing actions are disabled. Duplicate save and search actions are intercepted, and search tasks are canceled on closing. A NAS save already started is still allowed to finish completely.

Still-image selection covers the first **120 seconds** (or the duration of shorter videos). The limit applies to playback, forward/backward skips, and image acceptance.

These are preventive corrections for possible memory and focus problems. Without a device crash report, the cause of the reported crash is unconfirmed. Apple TV testing must cover: repeatedly opening/closing the editor, entering title/year/description, TMDB search, a large NAS image, still-image selection, Save, and Cancel. If termination recurs, provide the complete .ips crash report from Xcode Devices and Simulators / Device Logs (including Exception Type and backtrace; JetsamEvent for a memory-related termination).

The framework-loading fix from Build 20 and unlimited scan from Build 18 remain. The entire library is therefore already processed rather than only 200 files.

## New in Build 20: load AMSMB2 at Apple TV startup

The dynamic AMSMB2 framework's install name is explicitly set to `@rpath/$(EXECUTABLE_PATH)` in Debug and Release, with the base set to `@rpath`. The app therefore loads it from its embedded Frameworks directory rather than the absolute path `/Library/Frameworks/AMSMB2.framework/AMSMB2`. The existing Embed Frameworks phase with CodeSignOnCopy and app runpaths remain active. The project generator contains the same correction.

Extract the new ZIP separately and open its project. In Xcode, choose **Product → Clean Build Folder** once, then run again with the **VideoAtNAS** scheme and the Apple TV as the destination. The app does not need to be deleted for this step. Project structure and settings have been checked here; an Xcode build and device test are still pending.

## From Build 19: progress throughout synchronization

The status shows every movie with its position/total count and the current step: NAS metadata, TMDB search, movie details, image retrieval, NAS saving, and local image cache. Separate messages for sorting and saving the catalog appear at the end. Previously, the counter updated only for a new TMDB search and stayed at that number while already matched movies were processed. Recursive file discovery now also counts all findings in the current run, including already cataloged files.

The metadata-directory overview is loaded once per scan instead of again for every file. Individual movie revisions are still read from the NAS. Changes to the directory overview during a scan are picked up by the next scan. Interactive saving still checks the current NAS state with a fresh overview. The synchronization report lists files taking at least ten seconds to process; this includes all steps for the file. The change eliminates avoidable directory requests; no specific runtime improvement is guaranteed without NAS testing.

## From Build 18: automatic synchronization without a file-count limit

The previous 200-file test limit has been completely removed. When automatic TMDB matching is enabled, all discovered videos, including all subfolders, are considered. Already matched movies and manual entries are retained; missing TMDB images are also added beyond the previous position 200. Settings and the synchronization report no longer show a test limit. **Abgleichen** (Synchronize) also processes files previously skipped because of the limit. The operation can still be canceled.

The following sections document earlier builds; their 50-/200-file limits no longer apply from Build 18 onward.

## From Build 17: full-size preview from the start

Still-image selection reserves a 490-point-high area as soon as it opens. The player and still image receive the same explicitly calculated 16:9 surface within it. Size no longer depends on whether a still image is already available after a time jump. The video's aspect ratio is preserved; other movie formats receive black borders. The 60-second preview and 200-file limit remain.

## From Build 16: release year as a prefix

The shared title routine recognizes `yyyy - Titel` as a year plus movie title, regardless of the majority numbering pattern in the folder. Example: `1979 - Alien (eng).mkv` → **Alien**, year **1979**. This also applies to informative parent folders and display of previously saved prefixed titles. For file-based search suggestions, the prefix year takes precedence over an additional trailing year. An explicitly saved year retains priority; only empty years are supplemented for display. Original files and saved records are not automatically rewritten. Without the separator, `1917` and `2001 A Space Odyssey` remain complete movie titles.

## From Build 16: visible still image after time jumps

After −5/−1/+1/+5 seconds, still-image selection generates its own decoded preview image using AVAssetImageGenerator. It stays visible over the player surface until playback resumes or a new image loads. “Dieses Bild übernehmen” (Use This Image) uses exactly this image and its actual timestamp. A progress indicator appears while loading; errors are shown in the dialog. Closing cancels the image request. The existing 60-second preview limit and 200-file TMDB test remain.

## From Build 15: TMDB test run with 200 files

Automatic TMDB matching now considers the first **200 video files** instead of 50, still sorted by full relative NAS path. Existing matches count toward the limit and are retained. Missing TMDB images are also added within these 200 positions. All videos are still cataloged. The synchronization report shows the new limit.

## From Build 14: clean up titles based on neighboring files

Discovered video files are evaluated per immediate directory. If there are at least two videos and more than 50% begin with `nn - Titel` or `nn Titel` (a two-digit number), this prefix is hidden for all correspondingly named videos in that directory. Both patterns count together; subfolders are evaluated separately. Files without a prefix are retained. The previous unambiguous prefix rules still apply.

Language groups such as `(eng)` and `(de)` do not appear in the title derived from the filename. A release year before the extension is used as the year. Example: `12 X-Men II (eng) 2003.mp4` → `X-Men II`, year `2003`, if the directory is predominantly numbered. Outside such a directory, titles such as `12 Monkeys` are retained. Cleaned titles apply in all views, sorting, and search suggestions. Parent folders continue to supplement ambiguous filenames.

Evaluation occurs when loading the existing catalog without rescanning, and after complete file discovery. A new synchronization accounts for added or removed files. NAS filenames and saved manual/online metadata are not rewritten. For saved titles, an additional prefix identified by the majority rule is removed only if its number matches the file number.

## From Build 14: remove numbering followed by whitespace

Screenshots showed previously unrecognized prefixes such as **02 X-Men II**, **02 Die Lange Nacht**, and **03 Sir Quickly Und Die Frauen**. Title processing now also removes two-digit, zero-prefixed numbers (00–09) followed only by whitespace. Periods and underscores in filenames are normalized before additional cleanup. Previously supported prefixes with brackets or explicit separators remain supported. Actual numeric titles such as **12 Monkeys**, **1917**, and **2001 A Space Odyssey** are retained; numbers without a leading zero or separator are not removed indiscriminately.

All Movies, Folders, Continue Watching, the detail heading, and the still-image preview use the same calculated display name. Library search and alphabetical sorting (including when loading an old catalog) use the cleaned title. Suggestions for manual and automatic TMDB search are also cleaned, including relevant parent directories. Existing saved metadata titles are processed only for display/search suggestions and are not overwritten on the NAS. Filenames remain unchanged.

After installation, existing titles are cleaned immediately. **Abgleichen** starts new automatic TMDB attempts using the cleaned file titles. From Build 15, the limit is the first 200 files; beyond that, use Edit Details → TMDB Search. Existing matches and manual entries are still retained. The rule improves search terms but does not guarantee a TMDB result or an unambiguous match.

## From Build 12: select a still image and TMDB search guidance

**Details bearbeiten → Standbild aus Video** (Edit Details → Still Image from Video) opens a moving preview of the first 60 seconds (or to the end of shorter videos). Play/Pause also works through the remote; the −5/−1/+1/+5-second buttons allow scene selection. **Dieses Bild übernehmen** generates a JPEG at the selected time and transfers it into the editor. Only **Speichern** (Save) saves it to the NAS using revisions, like other images. Cancel discards the selection. The source file is not modified.

The preview initially supports MP4, M4V, and MOV with AVFoundation-supported codecs. MKV/AVI/WMV remain excluded. An AVAssetResourceLoader reads targeted SMB byte ranges, including container information at the file end. A complete playback download is neither required nor created in the local Playback cache. Playback and selectable image time are limited to 120 seconds. This time limit is not an exact network-byte limit: AVFoundation may additionally request container data, keyframes, and buffer data. A total limit of 256 MiB per open preview dialog prevents unlimited transfers; exceeding it displays an error. Closing stops further read requests; an SMB block already in progress may finish reading. For very high bitrates or problematic containers, use an online/NAS image.

**Manual TMDB search:** only the entered title is sent, with no year parameter or subsequent year filter. The year recognized from the filename/folder is explicitly only a hint. Up to the first three results in TMDB order are offered with title, year, and description; selecting one transfers its metadata and available image into the editor. Search status, an empty result list, and API/connection errors are now displayed separately. The Enter key can also trigger a search.

**Automatic synchronization:** the detected year is still checked for safe matching. If matching titles exist only with a different year, the synchronization report lists up to three such candidates and points to manual search without a year filter. No uncertain match is saved automatically.

## From Build 11: consistent movie gallery

All Movies, Folders, and Continue Watching use the same two-column grid. Movie titles appear at 20 instead of 25 points, additional information at 17 instead of 20 points. Titles can span two lines. Explicit numbering prefixes such as (01), 02 -, or 03_ are removed for display and file-based search suggestions. Saved titles and files are unchanged. Numeric titles such as 1917, 2001 A Space Odyssey, and 12 Monkeys are retained. Navigation at the right and bottom grid edges still accounts for two columns.

## From Build 10: remove language suffixes from file titles

Filenames such as `Brothers_(ger_2024).mkv`, `Bridge_of_Spies_(ger_2015).mkv`, or `Constantine_(ger)_2005.mp4` are displayed as **Brothers**, **Bridge of Spies**, and **Constantine**. The year is retained. Technical language suffixes in parentheses/square brackets are recognized even if year or codec processing leaves only an incomplete fragment such as `(ger`. This also applies to search suggestions from parent folders. Complete title qualifiers such as `(Director's Cut)` and words such as `German` within a normal title are retained.

Tiles and automatic/manual TMDB search suggestions use the same cleaned derivation. Files on the NAS, manually saved titles, and already matched online titles remain unchanged. After installation, the cleaned fallback title appears when the catalog is displayed again; no new NAS scan is required. Another synchronization can retry previously failed matches, with the 200-file limit from Build 15 onward.

## From Build 9: TMDB test limit of 50 video files

Only the first **50 video files** per synchronization, sorted ascending by full relative NAS path, are considered for automatic TMDB requests. This fixed order is independent of the order in which the NAS supplies files. Already matched movies count toward these 50 positions; another synchronization does not automatically process the next 50. Automatic retrieval of missing TMDB images is also limited to these 50 files. The limit concerns video files, not the number of HTTP requests or TMDB search results.

All videos, including all subfolders, are still cataloged. Existing metadata and images are loaded from the NAS for every file. For files from position 51 onward, the synchronization report marks automatic TMDB requests as skipped because of the test limit and states the total count. Manual search through Edit Details remains unrestricted. Settings shows the active limit.

## From Build 8: focus on Play and Edit Details

Both detail buttons have unique focus targets per movie. Clicking a movie tile leads directly to Play/Resume. At the right edge of the movie grid, Right also leads to Play. In the details, Down leads to Edit Details and Up returns to Play; Left leads to the associated movie tile. After the editor or player closes, the corresponding detail button is set as the focus target again. Clicking the already selected tile again does not republish the movie selection.

The message for a file AVPlayer cannot play now gives the file path and explains that TMDB metadata and online images can still be edited independently. This message occurs only in the playback path, not during TMDB matching.

The actual focus workflow still needs testing on Apple TV.

## From Build 7: focus in the synchronization report

The report button now has its own focus target, and the status line its own focus area. From the last movie row, Down leads to the report; Up returns to the selected visible movie. The report dialog has separate focus targets for the scrollable content and Close button. After closing or pressing Back, focus returns to the report button. A pending folder-focus request must not move into the library while the report is open. An unchanged movie selection is not republished.

This change has been statically checked; confirmation of its behavior on Apple TV is still pending.

## From Build 6: TMDB matching and search navigation

Automatic matching looks for one unambiguous matching movie among all returned results rather than requiring exactly one result overall. Title numbering such as “02 -” is removed; “Tuerme” and “Türme” are treated equally in comparisons. A parent folder can supplement a franchise title. Title and, where applicable, year must still match; multiple matching TMDB IDs are not accepted automatically. Up to five results pages per search term are checked completely; broader searches require manual selection.

The token is checked through the TMDB configuration endpoint when enabled automatic matching is saved and before scanning. The app expects the long API Read Access Token. Online errors no longer prevent NAS file synchronization. An **Abgleichbericht** (Synchronization Report) in the bottom bar shows search terms and results per movie, as well as access, image, and write errors. It remains available until the next scan or app restart. Manual entries and existing matches are retained; empty records without manual entries are searched again. Missing images for existing TMDB matches are requested again.

In the library, Down moves from the search field to the first movie, and Left to the view buttons. In TMDB search, the first result receives focus after searching. Up/Down navigates the list; Left leads to the search field and Right to the search button. The list scrolls to the focused result.

## Folder navigation

Folders have their own scrollable native list with explicit focus targets. Opening the folder view or a subfolder focuses the first subfolder, or the first video in a leaf folder. Use Up/Down to scroll through folders and click to open. Right leads to the movie gallery; “Übergeordneter Ordner” (Parent Folder) goes back. The gallery shows two columns in this view. Search is cleared when switching folders. Only folders containing cataloged videos remain visible.

## Native Xcode targets

SMB support is built directly by three native targets in the same Xcode project file:

1. **SMB2Core**: 55 C files built as a static library.
2. **AMSMB2**: 11 Swift files built as a dynamic framework, with an explicit dependency on SMB2Core.
3. **VideoAtNAS**: app with an explicit dependency on AMSMB2, with the framework linked, embedded, and signed.

Header search paths and the existing SMB2 module definition are explicitly configured for the Swift targets. The build uses no Swift package references. The included package manifests are retained only as provenance documentation.

The ZIP extracts into its own **VideoAtNAS-Build15** folder. Open **VideoAtNAS.xcodeproj** there. The `Vendor` folder must be beside `Sources` and the project file. Signing or initial Xcode setup may still require internet access.

For diagnostics, first run this in the project folder on the Mac:

```bash
bash Scripts/build-smb.sh
```

This script first checks C-module import using the Apple TV simulator SDK and then builds the AMSMB2 framework with its C dependency. The log is at **Build/Build15-smb.log**. It does not connect to the NAS or require signing. The full build scripts save their logs at **Build/Build15-release.log** and **Build/Build15-simulator.log** respectively. If an error occurs, the first compiler error in these logs is decisive; a later missing-dependent-module message may be a follow-on error.

## Install on Apple TV

1. Extract the ZIP and open **VideoAtNAS.xcodeproj** in Xcode.
2. Use the **complete ZIP including `Vendor`**. Xcode additionally downloads FFmpegKit 6.1.3 through Swift Package Manager; wait for the initial download. AMSMB2 **4.0.3** and its associated libsmb2 sources are included and built through the native framework/library targets.
3. In Xcode, sign in with your Apple Developer account under **Settings → Accounts**. Team **VB36H697U7** is already entered for **Debug and Release**. The bundle ID is `de.stephanstumpf.VideoAtNAS`.
4. Use the Apple TV and Mac on the same local network. Pair the Apple TV with Xcode under **Window → Devices and Simulators**, and enable Developer Mode if necessary.
5. At the top, select the **VideoAtNAS** scheme and your Apple TV; install with **Run / ⌘R**. The app is named **Video@NAS** on the home screen.

Requirements: full Xcode with the tvOS SDK, Xcode 27.1 recommended; target system tvOS 17 or later. For simulator testing, choose an Apple TV simulator device. The simulator must be able to reach the NAS over the Mac's network.

Alternatively, in the project directory:

```bash
bash Scripts/build-release.sh
```

The script first checks C-module import using the tvOS SDK, runs the Swift core tests, and creates a signed device archive at `Build/VideoAtNAS-Build23.xcarchive`. It does not install the app automatically. During initial signing, Xcode may request keychain access or account sign-in.

An unsigned simulator build is possible with:

```bash
bash Scripts/build-simulator.sh
```

**Validation status of this delivery:** Swift files checked with a Swift syntax parser; project file read using an OpenStep parser, and native target dependencies, linking, framework embedding, source-file assignments, signing, plists, asset references/image sizes, and shell scripts checked. The creation environment lacks Xcode, a Swift compiler, and Apple SDKs. Therefore, **no tvOS compilation, signed app archive, or device test** has been performed here. The Swift core tests are included and run on your Mac. This delivery does not claim a successful Apple TV build.

## Set up the NAS

Use the gear icon to enter a hostname or IPv4 address **without `smb://`**, for example `192.168.1.20`. Enter the share separately, for example `Videos`. Leave the starting folder blank for the whole share, or specify a path such as `Filme/Archiv`. The scan includes all further subfolders.

The username and password must belong to the NAS. A blank username means guest access. A domain is optional. The network share must support SMB2/3. The first version targets an ordinary home network using hostnames or IPv4, rather than IPv6 literals and custom ports.

**Verbindung prüfen & speichern** (Test Connection & Save) checks that the starting folder is readable. Write permission is required only when actually saving. The management folder defaults to `.VideoAtNAS` at the share root. It can be changed to another share-relative path; its parent directory must already exist for the first scan. Changing this path does not move existing metadata.

Then select **Abgleichen** (Synchronize). The first scan reads the entire subfolder structure. Links are not followed; hidden folders and files are skipped. Files with the same name in different subfolders remain separate.

## Gallery and remote control

- **Alle Filme (All Movies):** one combined gallery independent of folder structure.
- **Ordner (Folders):** navigate folders containing cataloged video files. Videos from the current folder are displayed.
- **Weitersehen (Continue Watching):** locally saved playback positions from ten seconds onward.
- **Suche (Search):** filters by the displayed title.
- The detail card on the right updates as you navigate. Select **Abspielen / Fortsetzen** (Play / Resume) or **Details bearbeiten** (Edit Details) there. A long press on a movie tile opens the same actions in a context menu.
- **Info:** app version, app icon, attribution, and notes.

## Metadata and thumbnails

The public source is **The Movie Database (TMDB)**. Obtain your own **API Read Access Token** at https://www.themoviedb.org/settings/api. The long Bearer/Read Access Token is required, not the shorter v3 API key. Enter it in Settings; do not put credentials in the source code.

Use **Details bearbeiten → Onlinebild / Film auf TMDB suchen** (Edit Details → Search TMDB for an Online Image / Movie) to search for a title and select a result. The German title, description, genres, and year, plus a backdrop image (or a poster as a fallback), are transferred into the dialog. Only **Speichern** (Save) writes them to the NAS. **Abbrechen** (Cancel) discards the draft.

Optional automatic matching is initially off. After enabling it and running **Abgleichen** again, matching titles are searched for. Details and errors appear in the **Abgleichbericht**. Automatic matching considers normalized titles, the year, and supplementary folder context. Existing manual entries are not overwritten. Failed online requests are logged; NAS file synchronization continues.


You can edit the title, year, genre, and description. Alternative image sources:

- **Standbild aus Video (Still Image from Video):** select from the first 120 seconds of an Apple-compatible MP4/M4V/MOV file. Only required video ranges are loaded over SMB; there is no complete download.
- **Bild vom NAS wählen (Choose Image from NAS):** enter the share-relative path to a JPEG/PNG file, for example `Bilder/cover.jpg`. Build 14 does not yet have a graphical file picker for this.

Without a matched online image or a manually generated/selected image, the gallery shows a designed placeholder tile. The scan does not download every video in full to generate still images automatically.

## Saving using the mp3EditPlayer approach

As with mp3EditPlayer, there is a permanent source and a local SQLite display catalog. App startup uses only the saved catalog and does not trigger an automatic NAS scan. Images are cached locally.

The difference: mp3EditPlayer writes ID3 tags and cover art directly into MP3 files. **Video@NAS does not modify video files.** Cross-format movie information and images are stored separately in the NAS management folder.

Its structure:

```
.VideoAtNAS/
  <SHA256 of host/share/starting folder>/
    <SHA256 of full share-relative video path>/
      <Revision>-<UUID>.json
      <UUID>.jpg
```

JSON contains the schema version, NAS/path mapping, online values, manual entries, TMDB ID, image path, image source, and modification time. Manual entries are treated as a complete manual record and take precedence over online values. Video duration is read from the video, not taken from TMDB.

Saving first writes a temporary file in the same NAS folder, reads it back for byte verification, and then renames it to a unique revision name. Previous revisions are not deleted. If there is a new image, the movie record is published only after that image has been completely saved. A failed online-image request does not prevent acceptance of text metadata and is retried during the next synchronization. If an editing conflict is detected beforehand, saving is canceled with a notice. Build 14 has no distributed lock for exactly simultaneous writes from multiple devices; in such cases, revision-name order decides. Restoring older revisions does not yet have a dedicated interface.

If writing to the NAS fails, the editor stays open with the entered values. If only the subsequent local update fails, the successful NAS save is explicitly stated. Another synchronization restores the local catalog.

NAS synchronization compares file size and modification time, retains the existing duration only for unchanged files, and rereads metadata available on the NAS. Only a completely successful synchronization replaces the local catalog and removes entries no longer found. On error or cancellation, the previous catalog is retained; NAS revisions already written remain valid.

## Video playback in Build 23

**SMB streaming from Build 22 onward:** AVPlayer receives requested file ranges in blocks of at most 256 KiB. A complete download before playback starts is no longer needed. For seeking, the player loads ranges at the new position.

MP4, M4V, MOV, MKV, AVI, MPG, MPEG, TS, M2TS, WMV, and WebM are cataloged. Apple supports its native containers and codecs; FFmpeg extends playback depending on the included decoders. A file extension alone does not guarantee playability. There is no NAS transcoding or separate online subtitle search; embedded audio and subtitle tracks can be selected through the shared interface. Exact behavior depends on the file and selected player.

The playback position is saved on this Apple TV every 30 seconds and when leaving the player. It is reset when the video finishes completely. A device restart or cache loss may lose the last locally saved position.

## tvOS storage

The SQLite catalog and images are stored in `Caches/VideoAtNAS` inside the app container; earlier builds stored complete playback files in the `Playback` subfolder. Build 22 no longer uses these. tvOS may remove cache files. Edited movie information and images are therefore stored permanently on the NAS. After cache cleanup, select **Abgleichen**. Playback positions are not written to the NAS; in Build 14 they are device-specific.

Connection settings and player selection are stored in UserDefaults. The NAS password and TMDB token are stored in the keychain. No analytics, tracking, or advertising services are built in. A TMDB search sends the search term and API token to TMDB; images are retrieved from its image server.

## Project files

- `Sources/`: complete Swift source code.
- `Resources/Assets.xcassets`: two-layer tvOS app icon in small and large sizes, Top Shelf images, in-app logo, and official TMDB logo.
- `Resources/PrivacyInfo.xcprivacy`: Required Reason API categories used.
- `Help.html`: brief German-language instructions for the browser on your Mac.
- `Tests/`: core tests for path validation, manual entries, JSON, and local SQLite persistence.
- `Design/`: master icon and creation notes; the UI mockups are design references, not runtime screenshots.

## Sources and licenses

KSPlayer 2.3.4: https://github.com/kingslay/KSPlayer/tree/2.3.4 — source under GPL-3.0; license in the Vendor directory and at `Licenses/KSPlayer-GPL-3.0.txt`. The original package-manifest text and documented modification are included; `Vendor/KSPlayer-PROVENANCE.json` contains provenance and SHA-256 checksums. The app uses KSMEPlayer directly rather than globally switching KSPlayer's default engine.

FFmpegKit 6.1.3 by kingslay: https://github.com/kingslay/FFmpegKit/tree/6.1.3 — not the discontinued arthenica/ffmpeg-kit package. Xcode downloads the pinned source/binary revision. The upstream license (GPL-3.0), README, and package manifest are under `Licenses/FFmpegKit-*`. Other components have their own license terms. This delivery is for your development/device testing; any later public distribution must account for the licenses actually included.


AMSMB2: https://github.com/amosavian/AMSMB2/tree/4.0.3 — integrated as an included native dynamic framework; the C library is built by the native SMB2Core target. Its LICENSE and the libsmb2 license text are under `Licenses/`. All required runtime sources are under `Vendor/AMSMB2`, including the exact libsmb2 commit associated with AMSMB2 4.0.3, `aff9fa6ba9f41cfd3c15d184554601ec3f6d8d03`. Package manifests from earlier integration variants are included only as documentation; the current Xcode build does not use them. AMSMB2 and libsmb2 runtime sources are unchanged; `Vendor/PROVENANCE.json` documents provenance and file checksums. Recheck license requirements and dependencies before any later public distribution.

TMDB: https://developer.themoviedb.org/docs/faq — noncommercial API use with attribution; commercial use requires an appropriate agreement. The official logo is included unchanged and visible in the Info window.

> This product uses the TMDB API but is not endorsed or certified by TMDB.

Icon and Top Shelf structure: https://developer.apple.com/library/archive/documentation/Xcode/Reference/xcode_ref-Asset_Catalog_Format/BrandAssetsType.html
