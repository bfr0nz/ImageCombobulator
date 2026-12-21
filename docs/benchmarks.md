# ImageCombobulator 1.4.0 performance and QA

[Back to the app](../README.md)

## How to read the two Mac results

The **M5 Ultra Mac Studio** and **base M6 MacBook Pro** represent different classes of Mac. At their [joint launch in August 2026](https://www.apple.com/newsroom/2026/08/apple-introduces-m6-and-m5-ultra-for-a-big-leap-in-performance-and-ai-compute/), Apple described the M5 Ultra as its most powerful chip to date and highlighted the M6’s single-threaded performance. The generation number alone tells you little about parallel RAW conversion.

| Test configuration | [Mac Studio · M5 Ultra](https://support.apple.com/en-us/128107) | [MacBook Pro · M6](https://support.apple.com/en-us/148300) |
| --- | ---: | ---: |
| CPU cores | 30 | 12 |
| GPU cores | 64 | 12 |
| Unified memory | 96 GB | 32 GB |
| Rated memory bandwidth | 1.2 TB/s | 170 GB/s |
| LibRaw median for six exports | 1.884 s | 12.45 s |
| ImageCombobulator median for six exports | 0.773 s | 1.57 s |
| Time saved vs. LibRaw | 1.11 s | 10.88 s |

**The multiplier depends on the baseline.** Divide the LibRaw time by the ImageCombobulator time for the same workload on the same Mac. The Studio’s 1.884 ÷ 0.773 gives **2.44×**. The MacBook Pro’s 12.45 ÷ 1.57 gives **7.9×**. The Studio completed both pipelines faster. Its much shorter LibRaw time explains why the ratio was smaller.

Both tests used two concurrent exports, five timed runs per pipeline and 98% sRGB JPEGs. The Studio used a landscape file and the [earlier MacBook Pro test](#historical-comparison-on-apple-m6) used a different, portrait-oriented file. The app builds and benchmark procedures also differed. These measurements cannot isolate the effect of CPU core count, GPU performance or memory bandwidth. The two decoders can also produce different colors and detail.

**For your own Mac**, use [Benchmark](../README.md#benchmark-this-mac) with a typical RAW from your camera. It measures 12 exports per run, so use photos per second to compare modes. Time a full folder of distinct images to estimate how long a shoot will take.

## Release measurements

The tests used a 30-core Apple M5 Ultra with 96 GB of unified memory, macOS 27.3 and optimized ARM64 builds compiled with Swift 6.4.4. We repeatedly exported the same [Sony a6700 ARW](https://raw.pixls.us/getfile.php/6735/nice/Sony%20-%20ILCE-6700%20-%2014bit%20%283%3A2%29.ARW) to local storage. Each JPEG was 6,192 × 4,128 at 98% quality in sRGB. Medians and ratios use unrounded timings. Repeated reads can benefit from caching. The screenshots show separate runs. For comparable timings, run one benchmark at a time and keep other workloads and power settings consistent.

| Workload | Pipeline | Seconds per run | Median |
| --- | --- | --- | ---: |
| 6 exports | LibRaw 0.22.1 | 1.896, 1.888, 1.884, 1.871, 1.874 | 1.884 s |
| 6 exports | Core Image and Metal | 0.753, 0.786, 0.764, 0.773, 0.784 | 0.773 s |
| 12 exports | Automatic | 1.485, 1.479, 1.486 | 1.485 s |
| 12 exports | Performance | 1.334, 1.356, 1.322 | 1.334 s |
| 60 exports | v1.3.1 Performance | 4.553, 4.458, 4.366 | 4.458 s |
| 60 exports | v1.4.0 Performance | 4.303, 4.295, 4.186 | 4.295 s |

### Six exports against a CPU baseline

[CompareLibRaw.swift](../Tests/CompareLibRaw.swift) ran two workers per pipeline, warmed up with two exports each and alternated which pipeline ran first across five pairs. Each timer covers RAW loading through JPEG writes. We decoded every output and checked its dimensions and sRGB profile outside the timer.

ImageCombobulator delivered **2.44× the throughput** of the CPU pipeline on this file. LibRaw 0.22.1 used its default 8-bit RGB processing without OpenMP. We center-cropped its 6,240 × 4,168 frame to match the Core Image output dimensions. Both used the same ImageIO encoder. The decoders differ in processing, rendering and metadata handling. This comparison cannot isolate the effect of GPU acceleration or establish identical image quality.

The benchmark alone needs LibRaw. These commands use the native library bundled in the macOS arm64 rawpy 0.27.1 wheel and the matching LibRaw headers. Run in Bash from the repository root with the linked landscape file.

```bash
set -eo pipefail
raw="/path/to/sony-a6700.ARW"
mkdir -p build/LibRaw
python3 -m venv build/cpu-env
build/cpu-env/bin/python -m pip install --only-binary=:all: rawpy==0.27.1
lib="$(build/cpu-env/bin/python -c 'import pathlib,rawpy; print(pathlib.Path(rawpy.__file__).parent)')"
curl -fsSL https://codeload.github.com/LibRaw/LibRaw/tar.gz/refs/tags/0.22.1 |
  tar -xz -C build/LibRaw --strip-components 1 LibRaw-0.22.1/libraw
swiftc -O -import-objc-header build/LibRaw/libraw/libraw.h -L "$lib" -lraw_r \
  -Xlinker -rpath -Xlinker "$lib" Sources/{Converter,Options}.swift Tests/CompareLibRaw.swift -o build/CompareLibRaw
build/CompareLibRaw "$raw"
```

### Twelve exports in the built-in benchmark

[Performance.swift](../Tests/Performance.swift) runs the app’s benchmark in Automatic, then Performance. Each mode warms up with one export, then runs three batches of 12. Times include scanning, RAW decoding, rendering, JPEG encoding and temporary writes. Cleanup runs outside the timer. The test also checks history persistence, cancellation and cleanup. The benchmark uses its own settings regardless of the main window’s export choices. Allow space for 12 temporary JPEGs. The app removes them after each batch. [Run it on your Mac](../README.md#test-mixed-raw-input-previews-and-performance).

### Sixty exports compared with v1.3.1

[LongRun.swift](../Tests/LongRun.swift) ran against both versions using Metal. Each fresh process did one warm-up export before timing a batch of 60. The order was previous/current, current/previous, previous/current. We observed four simultaneous exports in v1.3.1 and six to seven in v1.4.0. Median elapsed time fell by **3.7%**. With only three runs and a small gap, the gain is workload-specific.

<details>
<summary>Reproduce the 60-export test from a Git checkout</summary>

Run in Bash from the repository root with tags v1.3.1 and v1.4.0 available locally. Use the linked Sony a6700 ARW to repeat the release workload. Allow enough temporary disk space for 61 full-size JPEGs.

```bash
set -e
raw="/path/to/photo.ARW"
mkdir -p build
git show v1.4.0:Tests/LongRun.swift > build/LongRun.swift
for version in v1.3.1 v1.4.0; do
  mkdir -p "build/$version"
  for name in Batch Converter Options; do
    git show "$version:Sources/$name.swift" > "build/$version/$name.swift"
  done
  swiftc -O "build/$version"/{Batch,Converter,Options}.swift build/LongRun.swift -o "build/$version-test"
done
for version in v1.3.1 v1.4.0 v1.4.0 v1.3.1 v1.3.1 v1.4.0; do
  "build/$version-test" "$raw"
done
```

</details>

## Parallel export limits

[Processing modes](../Sources/Options.swift) use the smaller of two limits, one export per three active CPU cores or one per 6 GiB of installed memory, rounded down with a minimum of one. Automatic caps that at two, or one in Low Power Mode. Background runs one export at lower priority.

Performance starts with up to two exports. After twice as many successful exports as the current target, it measures output megapixels per second. The first measurement sets a baseline. It tries one more worker at a time up to the hardware limit. If throughput improves by less than 3%, it steps back one worker and stops increasing parallelism for that batch.

[The batch scheduler](../Sources/Batch.swift) lets work already in progress finish when macOS reports memory pressure. It limits parallelism to one until pressure clears, then restarts tuning. The worker limit counts simultaneous photo exports, not CPU threads or GPU utilization.

## Mixed camera test

[MixedRAW.swift](../Tests/MixedRAW.swift) converted all eight files in one batch, decoded every JPEG and verified sRGB, GPS exclusion, pixel totals and duplicate skipping. These files from [raw.pixls.us](https://raw.pixls.us/) are listed as CC0. We checked the source checksums before testing. The product screenshots use the a6700 file.

- [Canon - EOS 5D Mark III.CR2](https://raw.pixls.us/getfile.php/771/nice/Canon%20-%20EOS%205D%20Mark%20III.CR2)
- [Nikon - D7000 - 14bit 14bit compressed (Lossless) (3:2).NEF](https://raw.pixls.us/getfile.php/958/nice/Nikon%20-%20D7000%20-%2014bit%2014bit%20compressed%20%28Lossless%29%20%283:2%29.NEF)
- [Panasonic - DC-GH5 - 4:3.RW2](https://raw.pixls.us/getfile.php/1517/nice/Panasonic%20-%20DC-GH5%20-%204:3.RW2)
- [Canon - EOS 5D Mark III - 14bit 14bit (2.3471882640587).dng](https://raw.pixls.us/getfile.php/2204/nice/Canon%20-%20EOS%205D%20Mark%20III%20-%2014bit%2014bit%20%282.3471882640587%29.dng)
- [Sony - ILCE-7M3 - 14bit 14bit compressed (3:2).ARW](https://raw.pixls.us/getfile.php/2414/nice/Sony%20-%20ILCE-7M3%20-%2014bit%2014bit%20compressed%20%283:2%29.ARW)
- [Fujifilm - X-T3 - 14bit 14bit compressed (3:2).RAF](https://raw.pixls.us/getfile.php/2783/nice/Fujifilm%20-%20X-T3%20-%2014bit%2014bit%20compressed%20%283:2%29.RAF)
- [Canon - EOS R5 - 3:2.CR3](https://raw.pixls.us/getfile.php/4692/nice/Canon%20-%20EOS%20R5%20-%203:2.CR3)
- [Sony - ILCE-6700 - 14bit (3:2).ARW](https://raw.pixls.us/getfile.php/6735/nice/Sony%20-%20ILCE-6700%20-%2014bit%20%283:2%29.ARW)

## Historical comparison on Apple M6

The original project measurements below used a different Mac, source file and benchmark procedure. They predate 1.4.0 and were not rerun for this release.

Both pipelines ran natively on **ARM64** on the same MacBook Pro with the base Apple M6 and 32 GB of memory. ImageCombobulator uses Apple’s Core Image RAW decoder and shares a Metal rendering context across concurrent exports.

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
