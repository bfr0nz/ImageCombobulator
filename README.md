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

1. **Choose a destination.** Click **Choose…** beside **Destination** or keep `~/Pictures/Converted`.
2. **Set JPEG Quality.** The default is **98%**. The app remembers both settings.
3. **Add your photos.** Conversion starts as soon as you select or drop files.
   - **Individual photos** — Drag one or more ARW files from Finder into the dashed area or click **Choose Photos…**.
   - **Whole folder** — Drag a folder into the same area or click **Convert Folder…**. The app checks visible files directly inside the folder and ignores hidden files and subfolders.
4. **Find your JPEGs.** Follow the progress bar, then click **Show in Finder** to open the destination.

You can drop more files into a running batch. **Cancel** stops after the current photo finishes. Your originals stay intact. If a filename already exists, the app adds a number, such as `DSC01353 (2).jpg`.

## Read the batch summary

| Result | Meaning |
| --- | --- |
| Converted | JPEGs saved successfully. |
| Skipped | Files with an extension other than `.ARW`, including non-image files. Uppercase and lowercase ARW extensions both work. |
| Failed | The app couldn't read an input, develop a RAW photo or save a JPEG. Click **View Errors** for details. |

ImageCombobulator uses Apple Core Image. Camera and RAW mode support depend on your macOS version, and colors can differ from the camera's own JPEGs. Keep your RAW originals for editing because JPEG compression is lossy even at maximum quality.

## Test with a supported ARW

```sh
mkdir -p build
swiftc Sources/Converter.swift Sources/Batch.swift Tests/Smoke.swift -o build/test
build/test "/path/to/photo.ARW" build/test-results
```

The test exports the same photo twice, checks both JPEGs, skips an unrelated extension and checks that a damaged ARW does not stop the queue. It also checks empty, unsupported-only and mixed folders, including a mixed-case RAW extension and ignored nested files. Outputs stay under the ignored build directory.
