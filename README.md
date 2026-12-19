# ImageCombobulator

[![License MIT](https://img.shields.io/badge/License-MIT-22863a)](LICENSE) [![Latest release](https://img.shields.io/github/v/release/bfr0nz/ImageCombobulator)](https://github.com/bfr0nz/ImageCombobulator/releases/latest) ![macOS 14 or later](https://img.shields.io/badge/macOS-14%2B-333333) ![Apple silicon](https://img.shields.io/badge/Apple-silicon-333333) [![GPU Apple Metal](https://img.shields.io/badge/GPU-Apple%20Metal-0969da)](#performance-on-apple-silicon)

**Ultra-fast Sony RAW to JPEG conversion for Apple silicon Macs**

## [⬇ Download for Mac](https://github.com/bfr0nz/ImageCombobulator/releases/latest/download/ImageCombobulator.dmg)

**Apple silicon · macOS 14 or later · DMG**  ·  [Release notes and checksum](https://github.com/bfr0nz/ImageCombobulator/releases/latest)

No Terminal or developer tools required. Apple hasn’t notarized this app. [See first-launch instructions](#get-started).

Drop in a few Sony `.ARW` files or an entire shoot. ImageCombobulator uses **Apple Metal** to accelerate image processing on your Mac’s GPU and exports multiple photos in parallel. Full resolution, 98% JPEG quality and sRGB are the defaults. Your originals stay untouched and your photos stay on your Mac.

In our six-export benchmark, ImageCombobulator took a median of **1.57 seconds with Metal**. LibRaw on the CPU took **12.45 seconds**. [See the benchmark](#performance-on-apple-silicon).

[Get started](#get-started) · [Convert photos](#convert-photos) · [Conversion options](#conversion-options) · [Choose a processing mode](#choose-a-processing-mode)

<p align="center">
  <img src="docs/imagecombobulator.png" width="560" alt="ImageCombobulator in dark mode with the photo drop area, Convert Folder button, Pictures/Converted destination and 98% JPEG quality">
</p>

## Get started

1. [Download ImageCombobulator.dmg](https://github.com/bfr0nz/ImageCombobulator/releases/latest/download/ImageCombobulator.dmg) and double-click it in Downloads.
2. Drag **ImageCombobulator** onto the **Applications** folder in the window that opens.
3. Eject the disk image in Finder, then open **ImageCombobulator** from Applications.

### If macOS can’t verify the app

This build is locally signed without an Apple Developer ID and hasn’t been notarized by Apple. Expect a warning the first time you open it.

1. Dismiss the verification alert. If you trust the download from this repository, open **System Settings → Privacy & Security**.
2. Scroll to **Security** and click **Open Anyway** beside **ImageCombobulator**.
3. Confirm **Open** if prompted. Future launches of this copy should work normally.

If macOS reports malware or a damaged file, stop. Don’t override that warning. On a managed Mac, your administrator may restrict installations. [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445) explains the different alerts.

ImageCombobulator runs one copy per macOS user. Opening it again brings the existing window forward and keeps the current batch running.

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

## Convert photos

1. Click the blue folder beside **Destination** to choose where JPEGs go. The default is `~/Pictures/Converted`.
2. Leave **JPEG Quality** at **98%**, **Resolution** at **Original (recommended)** and **Color Space** at **sRGB** for full-size general-purpose JPEGs. Your choices persist between launches.
3. Set any [conversion options](#conversion-options) before you add photos. Drop files from Finder or click **Choose Photos…**. For a batch, drop folders or click **Convert Folder…**. Conversion starts immediately.
4. Follow the progress bar, embedded preview (when available), speed and estimated time remaining. Drop more items to extend a batch. **Pause** and **Cancel** let active photos finish. **Resume** continues a paused queue.
5. Review the summary in the main window. **Show in Finder** opens your JPEGs. **Done** clears the results.

The app leaves RAW originals in place. JPEG compression is lossy even at maximum quality. Apple's RAW decoder determines camera and RAW mode support, and colors may differ from in-camera JPEGs.

### Organize a batch

- **Include subfolders** scans nested folders. **Keep structure** recreates paths relative to the selected folder inside the destination. Otherwise, exports go directly into the destination. Hidden entries, symbolic links, nested packages and a nested destination folder are ignored.
- **Skip existing JPEGs** compares the intended output filename against existing JPG and JPEG files. It does not compare image content. Leave it off to keep both files with numbered names such as `DSC01353 (2).jpg`.

### Image settings

| Setting | Choices |
| --- | --- |
| Resolution | Original preserves the source dimensions. 4K and 1080p fit inside 3840 × 2160 or 1920 × 1080, rotating those bounds for portrait photos. Custom bounds use your width and height. Resizing preserves proportions without enlarging or cropping. |
| Color space | sRGB, Display P3 or Adobe RGB (1998). Each JPEG embeds its color profile. |

### Read the results

The inline summary reports active time, original and JPEG sizes for successful conversions, and the percentage difference. Your RAW files still occupy their original space.

| Result | Meaning |
| --- | --- |
| Converted | JPEGs saved successfully. |
| Unsupported | Visible files with extensions other than ARW, including non-image files. ARW capitalization does not matter. |
| Existing | Files skipped because the output name already exists. |
| Failed | A scan, RAW decode or JPEG write failed. **View Errors** shows details. After correcting a problem, use **Retry Failed** to rerun failed photos with their original settings and sequence numbers, using the currently selected destination. Rescan unreadable folders separately. |

## Conversion options

Click **Options** in the upper-right corner before starting a batch. Your choices save automatically. Click **Done** to return to the drop area.

<p align="center">
  <img src="docs/conversion-options.png" width="560" alt="ImageCombobulator Options screen showing the default metadata checkboxes, file name preview, Automatic processing mode and background notifications turned off">
</p>

### Metadata to keep

These settings control which details the app copies from the RAW file into the JPEG.

| Option | Default | What it does |
| --- | --- | --- |
| Camera, lens, exposure and capture date | On | Keeps available shooting details such as the camera model, lens, aperture, shutter speed, ISO and date taken. |
| Creator and copyright | On | Preserves existing author, credit and copyright information. Leave this on to keep your attribution when sharing photos. |
| GPS location | Off | Copies GPS coordinates if the camera recorded them. Leave this off to avoid sharing where you took a photo. |

### File names

By default, `DSC01353.ARW` becomes `DSC01353.jpg`. The **Example** line updates as you combine naming options. The original RAW file keeps its name.

| Option | What it does | Example with each option added |
| --- | --- | --- |
| Optional prefix | Adds text such as a project or event name. | `Beach_DSC01353.jpg` |
| Include date | Adds the capture date in `YYYYMMDD` format. If unavailable, the app uses the file creation date when available. | `Beach_20261215_DSC01353.jpg` |
| Replace original name with sequence | Replaces the camera’s file name with a number starting at `0001` for each new batch. | `Beach_20261215_0001.jpg` |

If you use **Skip existing JPEGs** with sequence numbers, give each shoot a distinct prefix so a matching file name from another batch won’t cause a photo to be skipped.

### Choose a processing mode

Under **Processing**, the line below the buttons shows your Mac’s rendering device and how many photos it can process at once. The screenshot shows two simultaneous exports on an Apple M6. Your Mac’s limits depend on its cores and memory. If Metal is unavailable, the app uses the default Core Image renderer.

| Mode | When to use it |
| --- | --- |
| **Automatic** (default) | Start here for everyday conversions. The app processes up to two photos at once, or one in Low Power Mode. |
| **Performance** | Try up to four at once for large batches. Compare elapsed time with Automatic using the same folder and an empty destination for each run. |
| **Background** | Process one photo at a time at lower priority while you edit photos or run other demanding apps. |

**Notify me when a batch finishes in the background** is off by default. Turn it on and allow macOS notifications to get an alert when a batch finishes while you’re using another app. This works with any processing mode.

## Privacy

ImageCombobulator processes your photos locally on your Mac. It doesn't upload photos or require an account or subscription. The app contains no ads or analytics.

## License

Copyright © 2026 [bfr0nz](https://github.com/bfr0nz).

ImageCombobulator is free and open source under the [MIT License](LICENSE). You can use it for personal or commercial work, modify it and redistribute it. Include the copyright and license notice when sharing copies or substantial portions of the software.

You can also read the license in **ImageCombobulator → About ImageCombobulator**.

## For developers

<details>
<summary>Build from source and package a DMG</summary>

On an Apple silicon Mac with recent Xcode Command Line Tools, run these commands from a checkout.

```sh
bash build.sh
open build/ImageCombobulator.app
```

To package the locally signed app, use Python 3 and the following commands. The packaging dependency stays in the build directory. It is not required to run the app.

```sh
python3 -m venv build/dmg-env
build/dmg-env/bin/python -m pip install dmgbuild==1.6.5
swift Tools/Installer.swift
build/dmg-env/bin/dmgbuild -s Tools/dmg.py ImageCombobulator build/ImageCombobulator.dmg
hdiutil verify build/ImageCombobulator.dmg
(cd build && shasum -a 256 ImageCombobulator.dmg > SHA256SUMS.txt)
```

</details>

### Test with a supported Sony ARW

Run from the repository directory with a RAW file that has capture metadata. Each test writes to a fresh directory under `build/test-results`.

```sh
mkdir -p build
for test in Smoke Features; do
  swiftc -O Sources/Converter.swift Sources/Options.swift Sources/Batch.swift "Tests/$test.swift" -o "build/$test" &&
    "build/$test" "/path/to/photo.ARW" build/test-results
done
```
