# Changelog

## 1.0.0 (2026-12-20)

### Breaking changes

- Ruby 3.4 or later is required.
- `outfile`, `grayscale`, `rgb`, `optimize`, `progressive`, `baseline`, `targa`, `arithmetic`, `dct`, `icc`, `restart`, `maxmemory`, `report`, `verbose`, `debug`, `qtables`, `qslots`, `sample` and `scans` now take effect. They raised `Mmozjpeg::Error` in 0.3.0.
- `version` and `memdst` are removed, because they don't produce an image.
- Values out of range raise `ArgumentError`. `quality` over 100 was accepted in 0.3.0.
- `infile` is passed to cjpeg as an absolute path.
- `supported?` returns `true` or `false` instead of a `Process::Status`, and returns `false` when cjpeg fails to run or isn't the one of mozjpeg.

### Added

- `revert`, `fastcrush`, `dc_scan_opt`, `notrellis`, `trellis_dc`, `notrellis_dc`, `tune`, `noovershoot`, `nojfif`, `quant_baseline`, `quant_table`, `smooth` and `strict` options.
- `quality` accepts a number, such as `quality: 80`.
- Support for mozjpeg 4.x in addition to 3.x (3.3.1 or later).

### Fixed

- `optimize` raised `ArgumentError` when called without `quality`.

### Security

- File names that begin with `-`, such as `-version`, are no longer parsed as switches of cjpeg.
- cjpeg no longer writes to `outfile` directly. It followed a symbolic link placed there, and emptied an existing file when it failed. An error while writing the output file raises `SystemCallError`.

## 0.3.0 (2021-04-16)

- Options that aren't supported raise `Mmozjpeg::Error` instead of being ignored.
- `supported?` no longer prints the version of cjpeg to the standard error.

## 0.2.0 (2021-04-07)

- Add `Mmozjpeg::Cjpeg.supported?`.

## 0.1.0 (2021-03-28)

- Initial release.
