# RazexHalo

**English** · [Русский](README.ru.md) · [Website](https://razex0lol.github.io/razex-halo/)

A native Mac menu bar app for working with files, keeping them on a temporary shelf and controlling playback. Built with Swift, SwiftUI and AppKit.

**[Download the universal DMG](https://github.com/RAZEX0LOL/razex-halo/releases/latest)** · macOS Ventura 13 or later · Apple Silicon and Intel

Open the disk image, drag RazexHalo into Applications and launch it from there. The app and DMG are signed with Developer ID. Apple has not notarized this build, so Gatekeeper may block the first launch.

The app follows your Mac’s language preferences. To switch between English and Russian, open System Settings → General → Language & Region → Applications.

## Shortcuts and controls

| Task | How to use it |
| --- | --- |
| Open the radial menu | Hold ⌥ ⌘ for about 0.4 seconds. |
| Process files | Start dragging from Finder, press ⌥ and drop onto an action. |
| Open the top panel | Hover near the camera or choose Top panel in the RazexHalo menu. |
| Keep files on the shelf | Drop files onto the panel. Click a file for actions or drag it to another app. |
| Control playback | Start playback in an app that supports Now Playing and open Music. |

On a Mac without a notch, hover at the center of the top edge. On a Mac with Dynamic Island, hover just below the center of the menu bar. Choose Settings → Position → Below Dynamic Island if automatic detection misses your display. The panel is a separate AppKit window. Automatic positioning uses the display name and safe area geometry.

## What it can do

- Export JPEG and PNG, compress images, resize to fit 1600 px, create ZIP archives and copy paths.
- Merge and rotate PDFs, export the first page and copy embedded text.
- Export MP4, 720p video and M4A audio for formats supported by AVFoundation.
- Save results as new files next to their originals. The source folder must be writable. The shelf stores file references until quit. Clearing it leaves originals in place.
- Process files locally. The color picker, area screenshot, copy path and PDF text actions write to the clipboard. macOS may request screen recording permission for screenshots.
- Use Liquid Glass on macOS 26 and later, and system materials on older versions.
- Display artwork and playback controls when supplied by the player. The waveform is a playback animation. You can turn the music widget off in Settings.

## Build and test

Use Xcode 26 or newer with the macOS 26+ SDK and Xcode command line tools selected. From the repository root, run

```sh
./build.sh
./test.sh
CPU=x86_64 ./test.sh
./package.sh
```

The universal app is written to `build/RazexHalo.app`. Packaging rebuilds the app and creates a DMG and SHA-256 checksum in `build/`. Local builds use ad hoc signing by default. To sign with Developer ID, set `SIGN_IDENTITY` in your environment. To also request notarization, set `NOTARY_PROFILE` to a notarytool profile stored in Keychain.

UI tests require a graphical Mac session. Running x86_64 tests on Apple Silicon requires Rosetta. If ffmpeg is available, the tests generate a video fixture and exercise media export. The app itself does not require ffmpeg.

## Third-party code

[MediaRemote Adapter](https://github.com/ungive/mediaremote-adapter) is included under the [BSD 3-Clause license](Vendor/MediaRemoteAdapter/LICENSE). See [ORIGIN](Vendor/MediaRemoteAdapter/ORIGIN) for the source revision. The music widget runs the adapter using system Perl to access the private MediaRemote framework. A macOS update may affect this integration.
