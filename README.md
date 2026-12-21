# ImageCombobulator

**Convert an entire shoot from RAW to JPEG on Apple silicon.** Drop a folder of Sony ARW or mixed camera RAW files. ImageCombobulator uses **Metal** to process photos in parallel and adjusts concurrency in Performance mode as throughput changes.

Inspect JPEG quality at **100% zoom**, track **photos and megapixels per second** on the live dashboard, and benchmark your Mac. Retry failed exports in a new folder with the original numbering and folder structure intact. Your photos stay on your Mac.

<p align="center">
  <a href="docs/dashboard.png"><img src="docs/dashboard.png" width="51%" alt="A Sony a6700 batch in progress with a live throughput chart, five active exports and memory use"></a>
  <a href="docs/quality-preview.png"><img src="docs/quality-preview.png" width="47%" alt="The quality preview compares the rendered RAW and a 98% JPEG with a movable divider and shows the encoded size"></a>
</p>

## [Download ImageCombobulator for Mac](https://github.com/bfr0nz/ImageCombobulator/releases/latest/download/ImageCombobulator.dmg)

**Apple silicon · macOS 14 or later · Free under MIT** · [Release notes and checksum](https://github.com/bfr0nz/ImageCombobulator/releases/latest) · [First launch](#get-started)

The DMG includes a locally signed app. Apple hasn’t notarized it. No account, subscription or developer tools required.

**How fast?** Six Sony a6700 exports took a median **0.773 seconds on an M5 Ultra Mac Studio** and **1.57 seconds in an earlier test on a base M6 MacBook Pro**. The Studio finished sooner, but the MacBook Pro showed a larger speedup over its own CPU baseline. [See why the numbers differ](#performance-on-apple-silicon).

[Camera support](#camera-support) · [Convert photos](#convert-photos) · [Options](#conversion-options) · [Benchmark your Mac](#benchmark-this-mac) · [Build from source](#for-developers)

## Camera support

Mix supported RAW formats in the same batch. Sony ARW is our primary test format. The app checks the file type, then uses Apple’s RAW decoder. Compatibility depends on camera model, capture mode and macOS version.

| Verified in the 1.4.0 test batch | Sample cameras |
| --- | --- |
| Sony ARW | α6700 and α7 III |
| Nikon NEF | D7000 |
| Canon CR2 and CR3 | EOS 5D Mark III and EOS R5 |
| Fujifilm RAF | X-T3 |
| Panasonic RW2 | DC-GH5 |
| Adobe DNG | DNG from an EOS 5D Mark III |

All eight [public test files](docs/benchmarks.md#mixed-camera-test) exported as readable sRGB JPEGs on macOS 27.3. Other camera RAW types recognized by macOS can work too. Check [Apple’s camera list for macOS 27](https://support.apple.com/127493) or use **Preview** to try your own file before converting a folder.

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

### Why the faster Mac showed a smaller speedup

Each row compares ImageCombobulator with CPU-based LibRaw **on the same Mac**. Times are medians for six exports of a Sony a6700 RAW, two at a time. Lower times are better.

| Test machine | LibRaw · CPU | ImageCombobulator · Metal | Throughput vs. LibRaw |
| --- | ---: | ---: | ---: |
| Mac Studio · M5 Ultra · 96 GB | 1.884 s | **0.773 s** | **2.44×** |
| MacBook Pro · base M6 · 32 GB · earlier test | 12.45 s | **1.57 s** | **7.9×** |

The Studio’s CPU baseline was much faster, so there was less room for a large multiplier. The MacBook Pro saved about **10.88 seconds** per six exports compared with LibRaw. The Studio saved about **1.11 seconds** and had the shortest export time overall.

The M5 Ultra is a high-end desktop chip. Our Studio has 30 CPU cores and 64 GPU cores, compared with 12 of each in the base M6 MacBook Pro. The tests also used different RAW files and procedures, so we can’t attribute the entire gap to the chips. [Compare the hardware and test conditions](docs/benchmarks.md#how-to-read-the-two-mac-results).

### Mac Studio results for v1.4.0

These tests ran on the M5 Ultra with macOS 27.3. Each used the same Sony a6700 RAW and 6,192 × 4,128 output at 98% JPEG quality in sRGB. Compare rows within each workload. For a realistic estimate on your Mac, [run the built-in benchmark](#benchmark-this-mac) with a RAW from your camera.

| Workload | Pipeline or mode | Median time | Photos/s |
| --- | --- | ---: | ---: |
| 12 exports · built-in benchmark | Automatic | 1.485 s | 8.08 |
| 12 exports · built-in benchmark | Performance | 1.334 s | 9.00 |
| 60 exports · Performance | v1.3.1 | 4.458 s | 13.46 |
| 60 exports · Performance | **v1.4.0** | **4.295 s** | **13.97** |

The 60-export test compares two versions of ImageCombobulator using Metal. Repeated reads can benefit from caching. A folder of distinct photos may give different results. [Individual runs, methodology and reproduction steps](docs/benchmarks.md)

### Benchmark this Mac

Choose **Benchmark**, select a mode, then **Choose RAW and Run**. One warm-up export precedes three timed runs of 12 copies of the same file. Each run includes input scanning, full-resolution RAW development, 98% sRGB JPEG encoding and temporary file writes. The timer excludes cleanup. Allow room for 12 JPEGs. The benchmark uses its own settings and deletes its temporary output after each run. The last ten results, including the source filename, are stored locally. **Clear History** removes them.

Compare modes with the same file, power settings and background workload. The median reduces the effect of a single outlier. Repeated exports can benefit from filesystem caching. For a real shoot, also time a folder of distinct files. This test measures ImageCombobulator only.

<p align="center">
  <img src="docs/benchmark.png" width="480" alt="Benchmark history showing individual run times and median throughput for Performance and Automatic">
</p>

## Convert photos

1. Click the blue folder beside **Destination** to choose where JPEGs go. The default is `~/Pictures/Converted`.
2. Leave **JPEG Quality** at **98%**, **Resolution** at **Original (recommended)** and **Color Space** at **sRGB** for full-size general-purpose JPEGs. Your choices persist between launches.
3. Set any [conversion options](#conversion-options) before you add photos. Drop files from Finder or click **Choose Photos…**. For a batch, drop folders or click **Convert Folder…**. Conversion starts immediately.
4. Follow the progress bar, embedded preview (when available), speed and estimated time remaining. Drop more items to extend a batch. **Pause** and **Cancel** let active photos finish. **Resume** continues a paused queue.
5. Review the summary in the main window. **Show in Finder** opens your JPEGs. **Done** clears the results.

The app leaves RAW originals in place. JPEG compression is lossy even at maximum quality. Apple's RAW decoder determines camera and RAW mode support, and colors may differ from in-camera JPEGs.

<p align="center">
  <img src="docs/imagecombobulator.png" width="540" alt="The main window with the RAW drop area, preview button, output folder and JPEG settings">
</p>

### Preview JPEG quality

Choose **Preview** and select one RAW. Move the divider to compare the rendered image before compression on the left with the decoded JPEG on the right. Both use the selected size and color space. Switch to **100%** and scroll to inspect individual pixels. Change quality to see the encoded size for this photo. **Use Quality** saves the setting and **Cancel** leaves it alone. No JPEG is written.

### Read the dashboard

The chart button beside **Benchmark** toggles the dashboard. Each point shows the cumulative photos per active second at one of the last 80 successful exports. MP/s counts output megapixels, so compare it at the same resolution. Active time includes scanning and excludes fully paused time. The dashboard shows the renderer, active exports, current worker limit, app memory footprint, memory pressure and Low Power Mode. The renderer identifies the selected device. It does not measure GPU utilization.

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
| Unsupported | Visible files outside recognized camera RAW types, including non-image files. A recognized RAW that cannot be decoded counts as failed. |
| Existing | Files skipped because the output name already exists. |
| Failed | A scan, RAW decode or JPEG write failed. **View Errors** shows details. After correcting a problem, use **Retry Failed** to rerun failed photos with their original settings and sequence numbers, using the currently selected destination. Rescan unreadable folders separately. |

## Conversion options

Click **Options** in the upper-right corner before starting a batch. Your choices save automatically. Click **Done** to return to the drop area.

<p align="center">
  <img src="docs/conversion-options.png" width="560" alt="ImageCombobulator Options screen showing the default metadata checkboxes, file name preview, Performance mode and background notifications turned off">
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

Under **Processing**, the line below the buttons shows your Mac’s rendering device and how many photos it can process at once. The screenshot shows a limit of ten on the M5 Ultra Mac Studio in Performance mode. The app starts with up to two and tests whether more workers help. Your Mac’s limits depend on its cores and memory. If Metal is unavailable, the app uses the default Core Image renderer.

| Mode | When to use it |
| --- | --- |
| **Automatic** (default) | Start here for everyday conversions. The app processes up to two photos at once, or one in Low Power Mode. |
| **Performance** | Starts with up to two exports. Tests another worker after two completions per worker. If output MP/s improves by less than 3%, it steps back one worker and holds there. Best suited to longer batches. |
| **Background** | Process one photo at a time at lower priority while you edit photos or run other demanding apps. |

The ceiling allows one worker per three active CPU cores and per 6 GiB of installed memory, using the lower limit with a minimum of one. A memory warning reduces the limit to one while active exports finish. Tuning restarts when pressure clears.

**Notify me when a batch finishes in the background** is off by default. Turn it on and allow macOS notifications to get an alert when a batch finishes while you’re using another app. This works with any processing mode.

## Our philosophy

- **Make the common job fast.** Drop a shoot, get full-size JPEGs, keep every original. Sony ARW is our primary test format. Other supported camera RAW files use the same workflow.
- **Show what Apple silicon does.** Use native Swift, Core Image, Metal and ImageIO. Let photographers see throughput and resource use without requiring them to manage the hardware.
- **Document the difference from legacy conversion methods.** Publish repeatable side-by-side results against a named baseline such as CPU-based LibRaw. Report the Mac, software, source files, concurrency, output settings, individual timings and median. Explain differences in rendering and quality, and publish regressions as well as gains. Keep comparisons between app versions separate from comparisons between RAW decoders.
- **Keep it simple and private.** Preview and benchmarking are optional. No catalog, account or upload is required.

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

### Test mixed RAW input, previews and performance

Use a supported Sony ARW and a second supported camera RAW. This test runs the built-in benchmark in Automatic and Performance modes, with isolated history and temporary output.

```sh
mkdir -p build
swiftc -O Sources/{Batch,Benchmark,Converter,Dashboard,Options,Preview}.swift Tests/Performance.swift -o build/Performance
build/Performance "/path/to/photo.ARW" "/path/to/photo.NEF"
```

To check a mixed batch, pass two or more supported files to this test. It decodes the JPEGs, checks color profiles, dimensions, GPS exclusion and output pixel totals, then verifies skip-existing behavior.

```sh
swiftc -O Sources/{Batch,Converter,Options}.swift Tests/MixedRAW.swift -o build/MixedRAW
build/MixedRAW "/path/to/photo.ARW" "/path/to/photo.NEF" "/path/to/photo.CR3"
```
