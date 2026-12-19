# ImageCombobulator

A native Apple silicon Mac app for turning Sony ARW photos into full-resolution sRGB JPEGs. Processing stays on your Mac. Apple Core Image develops the RAW data, so camera and RAW mode support depend on your macOS version. Colors can differ from the camera's JPEG rendering.

## Use

Open ImageCombobulator, choose a destination and JPEG quality, then drop one or more ARW files from Finder onto the drop area. You can also click **Choose Photos**. Conversion starts automatically.

For a batch, click **Convert Folder…** or drop a folder from Finder. The app processes visible files directly inside each selected folder, ignoring hidden files and subfolders. It converts ARW extensions in any capitalization to the selected destination. The summary counts successful conversions, skips for all other file types (including non-image files), and failures separately.

- Defaults to **~/Pictures/Converted** and **98%**. Both settings persist.
- Progress advances after each photo. Drop more photos to extend the batch. Cancel stops after the current photo.
- The app keeps your originals and numbers duplicate exports, such as `DSC01353 (2).jpg`.
- Failed files appear under **View Errors**. Other files continue converting.
- JPEG uses lossy compression even at maximum quality. Keep the RAW originals.

## Build

Use an Apple silicon Mac with macOS 14 or later and recent Xcode Command Line Tools. Run from the repository directory in Terminal.

```sh
./build.sh
open build/ImageCombobulator.app
```

The build is locally signed. You can drag the app into Applications. No third-party dependencies are required.

## Test with a supported ARW

```sh
mkdir -p build
swiftc Sources/Converter.swift Sources/Batch.swift Tests/Smoke.swift -o build/test
build/test "/path/to/photo.ARW" build/test-results
```

The test exports the same photo twice, checks both JPEGs, skips an unrelated extension and checks that a damaged ARW does not stop the queue. It also checks empty, unsupported-only and mixed folders, including a mixed-case RAW extension and ignored nested files. Outputs stay under the ignored build directory.
