# Video@NAS for Apple TV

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

## README

**Version 1.0 · Build 53 · Source snapshot: November 22, 2026**

Video@NAS is a German-language SwiftUI app for Apple TV that catalogs videos from a NAS over SMB, adds movie information and artwork, and plays them directly.

This directory contains the complete Xcode source project from `VideoAtNAS-v1.0-Build53.zip`. It does not contain a precompiled or signed Apple TV app.

## Features

- Movie gallery with **All Movies**, **Folders**, and **Continue Watching** views, title search, and native tvOS focus navigation.
- Recursive library synchronization over SMB2/3, plus a quick check of a folder's immediate contents when it is opened.
- Editable titles, year, genre, and description; manually entered information takes precedence over online values.
- Manual and optional automatic TMDB matching for movies and recognized TV episodes.
- Artwork from TMDB, the NAS, or a manually selected video frame.
- Apple/FFmpeg playback with a shared interface, resume support, and selection of available audio and subtitle tracks.
- Metadata and artwork stored on the NAS; a local SQLite catalog and image cache on Apple TV. Video files remain unchanged.

A file extension alone does not guarantee playback. Actual support depends on the container, codec, and selected player. NAS transcoding is not included.

## Requirements

- A Mac with the full Xcode installation and tvOS SDK installed; deployment target: **tvOS 17.0 or later**.
- For device testing: an Apple TV paired with Xcode and appropriate Apple developer signing.
- A reachable NAS with SMB2/3 and read access; metadata editing and cleanup also require write/delete permissions in the metadata area.
- Internet access for the initial Swift package download and for optional TMDB queries and artwork.
- Install the Metal toolchain if requested by Xcode.

## Open and Build in Xcode

1. Keep the complete project directory intact, particularly `Vendor/`, `Sources/`, `Resources/`, and `VideoAtNAS.xcodeproj` alongside one another.
2. Open **VideoAtNAS.xcodeproj** in Xcode and select the **VideoAtNAS** scheme.
3. Check your development team under **Signing & Capabilities**. The package already contains a team ID and the bundle ID `de.stephanstumpf.VideoAtNAS`; adjust these for your own signing as needed.
4. Allow Swift Package Manager to resolve the pinned **FFmpegKit 6.1.3** dependency.
5. Select an Apple TV or Apple TV simulator as the destination and start with **Run / ⌘R**.

Alternatively, run the following in Terminal from the repository root:

```bash
cd "Video@NAS for Apple TV"

# Simulator build without signing
bash Scripts/build-simulator.sh

# Signed device archive, including dependency checks and Swift tests
bash Scripts/build-release.sh
```

The release script creates `Build/VideoAtNAS-Build53.xcarchive` and `Build/Build53-release.log`. It does not install the app automatically. The simulator log is saved to `Build/Build53-simulator.log`.

The native targets are `VideoAtNAS` → `AMSMB2` → `SMB2Core`. KSPlayer is included as a local Swift package and integrates FFmpegKit 6.1.3. Do not omit the bundled vendor files.

## Configure the NAS and TMDB

In Settings, enter the hostname or IPv4 address **without `smb://`**, the share, and optionally a starting folder relative to the share. The username, password, and optional domain are your NAS credentials. An empty username means guest access.

**Test Connection & Save** (**Verbindung prüfen & speichern**) checks read access. The default metadata folder is `.VideoAtNAS` at the root of the share. Its parent directory must exist; changing the path does not move existing metadata.

Start a full library synchronization from Settings. For TMDB, enter your own **API Read Access Token** in the app settings; do not put credentials in the source code. The NAS password and TMDB token are stored in the Keychain.

## Build 53 Behavior

Opening a folder reads only its immediate SMB file listing, without recursion. After a successful check, another check is blocked for ten seconds. New videos appear before metadata enrichment; removed videos directly within the folder are removed from the local catalog. A queue fills in missing metadata and then cleans up verified orphaned NAS metadata for that folder. Sibling folders and subfolders are excluded from this cleanup.

If the directory listing fails or is incomplete, no videos are removed based on that listing and no folder cleanup is scheduled. A file that is still being copied may require another check later. Previously saved manual information is preserved.

In this source snapshot, **Synchronize Library** (**Bibliothek abgleichen**) and **Clean Up Metadata** (**Cleanup Metadaten**) in Settings both use the full recursive synchronization with cleanup. Cleanup is not an atomic NAS transaction: a network error or cancellation can leave it partially completed. The video files themselves are not deleted.

The catalog, image cache, and playback positions are stored locally; tvOS may remove caches. NAS metadata is stored separately. The app does not continue running in the background after it is closed.

## Project Structure

| Path | Contents |
| --- | --- |
| `VideoAtNAS.xcodeproj/` | Xcode project and shared scheme |
| `Sources/` | SwiftUI interface, library, SMB, TMDB, and playback |
| `Resources/` | Plists, privacy manifest, and asset catalog |
| `Vendor/` | KSPlayer, AMSMB2/libsmb2, and provenance records |
| `Scripts/` | Build, packaging, and utility tools |
| `Tests/` | Swift core tests and portable Python project checks |
| `Design/` | Design templates, icon master, and notes |
| `Licenses/` | Bundled license texts and upstream documentation |
| `Help.html` | Bundled German-language user guide |
| `VALIDATION*.md` | Bundled validation reports and outstanding device tests |
| `Docs/README-Build53-original.md` | Unmodified original README with build history |

## Validation Status and Development

The package documentation reports successful structure, syntax, and framework identifier checks. These do not establish that Xcode compilation, signing, Swift runtime tests, or Apple TV/NAS acceptance tests have passed. Outstanding scenarios are listed in particular in `VALIDATION-Build53.md`.

Portable checks:

```bash
python3 Scripts/verify_package.py
python3 Tests/test_project_graph.py
python3 Tests/test_framework_identifiers.py
```

The package checker requires Pillow; the project graph check requires `openstep-parser`. Run Swift core tests on a Mac with Xcode:

```bash
bash Tests/run-tests.sh
```

The original README, `START-HERE.txt`, and older help/validation documents contain some outdated build numbers or differing descriptions of behavior. This overview describes the bundled Build 53 code; the original documents remain available for reference.

## Components and Notes

The package includes KSPlayer 2.3.4, AMSMB2 4.0.3, and the associated libsmb2 sources; FFmpegKit 6.1.3 is obtained through Swift Package Manager. License texts and provenance records are located in `Licenses/` and `Vendor/`. No new license for the application is established here.

> This product uses the TMDB API but is not endorsed or certified by TMDB.
