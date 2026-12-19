# ImageCombobulator

**Ultra-fast Sony RAW to JPEG conversion for Apple silicon Macs**

Drop in a few Sony `.ARW` files or an entire shoot. ImageCombobulator uses **Apple Metal** to accelerate image processing on your Mac’s GPU and exports multiple photos in parallel. Full resolution, 98% JPEG quality and sRGB are the defaults. Your originals stay untouched and your photos stay on your Mac.

In our six-export benchmark, ImageCombobulator took a median of **1.57 seconds with Metal**. LibRaw on the CPU took **12.45 seconds**. [See the benchmark](#performance-on-apple-silicon).

[Get started](#get-started) · [Convert photos](#convert-photos) · [Choose a processing mode](#choose-a-processing-mode)

<p align="center">
  <img src="docs/imagecombobulator.png" width="560" alt="ImageCombobulator in dark mode with the photo drop area, Convert Folder button, Pictures/Converted destination and 98% JPEG quality">
</p>

## Performance on Apple silicon

### CPU vs. Metal GPU

Both pipelines ran natively on **ARM64** on the same Apple M6 Mac with 32 GB of memory. ImageCombobulator uses Apple’s Core Image RAW decoder and shares a Metal rendering context across concurrent exports.

| RAW processing pipeline | Median time for 6 JPEGs | Range over 5 runs |
| --- | ---: | ---: |
| CPU · LibRaw | 12.45 s | 12.37–13.17 s |
| **GPU · ImageCombobulator with Core Image and Metal** | **1.57 s** | 1.53–5.02 s |

**ImageCombobulator delivered 7.9× the throughput** of the CPU baseline in this test. The two pipelines use different RAW decoders, so the result includes differences in software as well as GPU acceleration. Colors and fine detail can differ.

<details>
<summary>How we measured conversion speed</summary>

- **Workload.** Each run exported the same Sony a6700 ARW six times, two at a time, using an optimized native ARM64 benchmark build. Each pipeline ran five times, alternating which ran first in each pair.
- **Output.** Both used the same ImageIO JPEG encoder at 98% quality in sRGB. LibRaw 0.22.1 produced a slightly larger frame, which we center-cropped to match the app’s 4,128 × 6,192 output. We verified the dimensions and color space of every JPEG.
- **Timing.** We timed RAW processing through the last JPEG write, excluding the interface, folder scan and output verification. The CPU baseline used LibRaw only for this benchmark. The app requires no LibRaw installation.
- **Results.** CPU times in seconds were 12.53, 12.40, 12.37, 12.45, 13.17. Metal times were 1.53, 3.04, 1.57, 5.02, 1.53. Repeated reads can benefit from caching. Times for a full shoot depend on the photos, storage, Mac and other workloads.

</details>

### Choose a processing mode

Open **Options → Processing** to see your Mac’s active rendering device and maximum simultaneous exports. If Metal is unavailable, the app uses the default Core Image renderer.

| Mode | When to use it |
| --- | --- |
| **Automatic** | Start here. The app processes up to two photos at once, depending on available cores and memory. Low Power Mode limits this setting to one. |
| **Performance** | Try up to four at once for large batches. Compare elapsed time with Automatic using the same folder and an empty destination for each run. |
| **Background** | Use one lower-priority worker while you edit photos or run other demanding apps. |

## Get started

You'll need a Mac with **Apple silicon (M-series)** running **macOS 14 or later** and recent Xcode Command Line Tools. If you already have the app, skip to [Convert photos](#convert-photos).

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

You can enable background completion notifications in **Options**. They’re off by default.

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
