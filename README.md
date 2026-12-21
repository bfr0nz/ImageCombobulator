# ImageCombobulator

**Convert an entire shoot from RAW to JPEG on Apple silicon.** Drop a folder of Sony ARW or mixed camera RAW files. ImageCombobulator uses **Metal** to process photos in parallel. Performance mode adjusts how many photos run at once as it measures export speed.

Inspect JPEG quality at **100% zoom**, track **photos and megapixels per second** on the live dashboard, and benchmark your Mac. Retry failed exports in a new folder without losing their sequence numbers or the folder layout you chose. Your photos stay on your Mac.

<p align="center">
  <a href="docs/dashboard.png"><img src="docs/dashboard.png" width="51%" alt="A Sony a6700 batch in progress with a live throughput chart, five active exports and memory use"></a>
  <a href="docs/quality-preview.png"><img src="docs/quality-preview.png" width="47%" alt="The quality preview compares the rendered RAW and a 98% JPEG with a movable divider and shows the encoded size"></a>
</p>

## [Download ImageCombobulator for Mac](https://github.com/bfr0nz/ImageCombobulator/releases/latest/download/ImageCombobulator.dmg)

**Apple silicon · macOS 14 or later · Free under MIT** · [Release notes and checksum](https://github.com/bfr0nz/ImageCombobulator/releases/latest) · [First launch](#get-started)

The DMG includes a locally signed app. Apple hasn’t notarized it. No account, subscription or developer tools required.

[Camera support](#camera-support) · [Convert photos](#convert-photos) · [Options](#conversion-options) · [Benchmarks](#performance-on-apple-silicon) · [Build from source](#for-developers)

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

Median time for six JPEG exports from a Sony a6700 RAW file.

| Test machine | LibRaw · CPU | ImageCombobulator · Metal | Throughput vs. LibRaw |
| --- | ---: | ---: | ---: |
| Mac Studio · M5 Ultra · 96 GB | 1.884 s | **0.773 s** | **2.44×** |
| MacBook Pro · base M6 · 32 GB | 12.45 s | **1.57 s** | **7.9×** |

Each speedup compares ImageCombobulator with LibRaw on the same Mac. The two tests used different files and procedures. [Full benchmark results](docs/benchmarks.md)

### Benchmark this Mac

Open **Benchmark**, select a mode, then click **Choose RAW and Run**. Each test times three batches of 12 exports at full resolution, 98% quality and sRGB. [How the benchmark works](docs/benchmarks.md#twelve-exports-in-the-built-in-benchmark)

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

- Turn on **Include subfolders** to scan nested folders. With **Keep structure** enabled, the app recreates the paths below each selected folder inside the destination. Otherwise, exports go directly into the destination. Hidden entries, symbolic links, nested packages and a nested destination folder are ignored.
- **Skip existing JPEGs** compares the intended output filename against existing JPG and JPEG files. It does not compare image content. Leave it off to keep both files when names collide, for example `DSC01353.jpg` and `DSC01353 (2).jpg`.

### Image settings

| Setting | Choices |
| --- | --- |
| JPEG quality | 80% to 100%, with 98% selected by default. |
| Resolution | Original uses the dimensions returned by Apple’s RAW decoder. 4K and 1080p fit inside 3840 × 2160 or 1920 × 1080, rotating those bounds for portrait photos. Custom accepts width and height limits of 1 to 65,535 pixels each. Resizing preserves proportions without enlarging or cropping. |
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

Under **Processing**, the app shows the rendering device and the maximum simultaneous exports for the selected mode. The dashboard shows the current limit. If Metal is unavailable, the app uses the default Core Image renderer.

| Mode | When to use it |
| --- | --- |
| **Automatic** (default) | Start here for everyday conversions. The app processes up to two photos at once, or one in Low Power Mode. |
| **Performance** | For longer batches. Starts with up to two exports and tries more in parallel while output speed improves. |
| **Background** | Process one photo at a time at lower priority while you edit photos or run other demanding apps. |

Limits depend on CPU cores and installed memory. Under memory pressure, the app lets active exports finish and limits new work to one photo at a time. [How the limits work](docs/benchmarks.md#parallel-export-limits)

**Notify me when a batch finishes in the background** is off by default. Turn it on and allow macOS notifications to get an alert when a batch finishes while you’re using another app. This works with any processing mode.

## Our philosophy

- **Make the common job fast.** Drop a shoot, get full-size JPEGs, keep every original. Sony ARW is our primary test format. Other supported camera RAW files use the same workflow.
- **Show what Apple silicon does.** Use native Swift, Core Image, Metal and ImageIO. Let photographers see throughput and resource use without requiring them to manage the hardware.
- **Document the difference from legacy conversion methods.** Publish repeatable side-by-side results against a named baseline such as CPU-based LibRaw. Report the Mac, software, source files, concurrency, output settings, individual timings and median. Explain differences in rendering and quality, and publish regressions as well as gains. Keep comparisons between app versions separate from comparisons between RAW decoders.
- **Keep it simple and private.** Preview and benchmarking are optional. No catalog, account or upload is required.

## Privacy

ImageCombobulator processes photos on your Mac without uploading them. It has no ads or analytics. Benchmark history stores your last ten results locally, including each source filename. Choose **Benchmark → Clear History** to remove them.

## License

Copyright © 2026 [bfr0nz](https://github.com/bfr0nz).

ImageCombobulator is free and open source under the [MIT License](LICENSE). You can use it for personal or commercial work, modify it and redistribute it. Include the copyright and license notice when sharing copies or substantial portions of the software.

You can also read the license in **ImageCombobulator → About ImageCombobulator**.

## For developers

<details>
<summary>Build from source and package a DMG</summary>

Use an Apple silicon Mac with recent Xcode Command Line Tools. Run the examples from the repository root in Bash or zsh. Replace the sample file paths with your own.

```sh
bash build.sh
open build/ImageCombobulator.app
```

After building the app, use Python 3 to create the DMG, checksum and standalone license file. The packaging dependency stays in the build directory. It is not required to run the app.

```sh
python3 -m venv build/dmg-env
build/dmg-env/bin/python -m pip install dmgbuild==1.6.5
swift Tools/Installer.swift
build/dmg-env/bin/dmgbuild -s Tools/dmg.py ImageCombobulator build/ImageCombobulator.dmg
hdiutil verify build/ImageCombobulator.dmg
cp LICENSE build/LICENSE.txt
(cd build && shasum -a 256 ImageCombobulator.dmg > SHA256SUMS.txt && shasum -a 256 -c SHA256SUMS.txt)
```

</details>

### Test with a supported Sony ARW

Use a Sony ARW with an EXIF capture date. Each test writes to a fresh directory under `build/test-results`. The tests deliberately include broken files, so some errors are expected.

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
mkdir -p build
swiftc -O Sources/{Batch,Converter,Options}.swift Tests/MixedRAW.swift -o build/MixedRAW
build/MixedRAW "/path/to/photo.ARW" "/path/to/photo.NEF" "/path/to/photo.CR3"
```
