# ImageCombobulator

Convert Sony RAW (`.ARW`) photos to full-resolution sRGB JPEGs on an Apple silicon Mac. Drop in a few photos or convert a whole folder. Your photos stay on your Mac.

<p align="center">
  <img src="docs/imagecombobulator.png" width="560" alt="ImageCombobulator in dark mode with the photo drop area, Convert Folder button, Pictures/Converted destination and 98% JPEG quality">
</p>

## Get started

You'll need an Apple silicon Mac running macOS 14 or later and recent Xcode Command Line Tools. If you already have the app, skip to [Convert photos](#convert-photos).

1. Click **Code → Download ZIP** on this page and double-click the ZIP in Finder to extract it.
2. Open Terminal, type `cd ` (including the space), drag the extracted folder into Terminal, then press Return.
3. Run these commands to build and open the app.

   ```sh
   bash build.sh
   open build/ImageCombobulator.app
   ```

For future use, drag **ImageCombobulator.app** from the **build** folder into **Applications**. The app is signed locally and has no third-party dependencies.

ImageCombobulator runs one copy per macOS user. Opening it again brings the existing window forward and keeps the current batch running.

## Convert photos

1. Click the blue folder beside **Destination** to choose where JPEGs go. The default is `~/Pictures/Converted`.
2. Leave **JPEG Quality** at **98%**, **Resolution** at **Original (recommended)** and **Color Space** at **sRGB** for full-size general-purpose JPEGs. Your choices persist between launches.
3. Drop files from Finder or click **Choose Photos…**. For a batch, drop folders or click **Convert Folder…**. Conversion starts immediately.
4. Follow the progress bar, embedded preview (when available), speed and estimated time remaining. Drop more items to extend a batch. **Pause** and **Cancel** let active photos finish. **Resume** continues a paused queue.
5. Review the summary in the main window. **Show in Finder** opens your JPEGs. **Done** clears the results.

The app leaves RAW originals in place. JPEG compression is lossy even at maximum quality. Apple's RAW decoder determines camera and RAW mode support, and colors may differ from in-camera JPEGs.

### Organize a batch

- **Include subfolders** scans nested folders. **Keep structure** recreates paths relative to the selected folder inside the destination. Otherwise, exports go directly into the destination. Hidden entries, symbolic links, nested packages and a nested destination folder are ignored.
- **Skip existing JPEGs** compares the intended output filename against existing JPG and JPEG files. It does not compare image content. Leave it off to keep both files with numbered names such as `DSC01353 (2).jpg`.
- **Options → File names** lets you add a prefix and capture date, or replace the original stem with a four-digit sequence. Dates use the file creation date if capture information is missing. Sequence numbers restart at 0001 for each new batch. Use a unique prefix if combining shoots.

### Image settings

| Setting | Choices |
| --- | --- |
| Resolution | Original preserves the source dimensions. 4K and 1080p fit inside 3840 × 2160 or 1920 × 1080, rotating those bounds for portrait photos. Custom bounds use your width and height. Resizing preserves proportions without enlarging or cropping. |
| Color space | sRGB, Display P3 or Adobe RGB (1998). Each JPEG embeds its color profile. |
| Options → Metadata | Keeps available camera, lens, exposure, capture date, creator and copyright fields by default. Location is opt-in. Only selected metadata fields are copied. |
| Options → Processing | Automatic balances available cores and memory with up to two simultaneous exports. Performance allows up to four. Background uses one lower-priority worker. Memory pressure limits new work to one photo at a time. |

Core Image uses a shared Metal context when available. The app runs only as a normal windowed application. Optional background completion notifications are off by default.

### Read the results

The inline summary reports active time, original and JPEG sizes for successful conversions, and the percentage difference. Your RAW files still occupy their original space.

| Result | Meaning |
| --- | --- |
| Converted | JPEGs saved successfully. |
| Unsupported | Visible files with extensions other than ARW, including non-image files. ARW capitalization does not matter. |
| Existing | Files skipped because the output name already exists. |
| Failed | A scan, RAW decode or JPEG write failed. **View Errors** shows details. After correcting a problem, use **Retry Failed** to rerun failed photos with their original settings and sequence numbers, using the currently selected destination. Rescan unreadable folders separately. |

## Test with a supported Sony ARW

Run from the repository directory with a RAW file that has capture metadata. Each test writes to a fresh directory under `build/test-results`.

```sh
mkdir -p build
for test in Smoke Features; do
  swiftc -O Sources/Converter.swift Sources/Options.swift Sources/Batch.swift "Tests/$test.swift" -o "build/$test" &&
    "build/$test" "/path/to/photo.ARW" build/test-results
done
```
