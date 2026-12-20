# Mmozjpeg

Wrapper library for mozjpeg.

## Installation

Ruby 3.4 or later is required.

First, install [mozjpeg](https://github.com/mozilla/mozjpeg) 3.3.1 or later, and put its `cjpeg` in `PATH`. Both 3.x and 4.x are supported. Homebrew provides 4.x, but doesn't link it.

Add this line to your application's Gemfile:

```ruby
gem 'mmozjpeg'
```

And then execute:

    $ bundle install

Or install it yourself as:

    $ gem install mmozjpeg

## Usage

`optimize` returns the compressed image and the exit status (`Process::Status`) of cjpeg.

```ruby
o, s = Mmozjpeg::Cjpeg.optimize(infile: "./spec/test.jpg", quality: "70,90")
File.binwrite("out.jpg", o) if s.success?
```

With `outfile`, the image is written to a file instead. An existing file is replaced, and is kept when cjpeg fails. An error while writing the file raises `SystemCallError`.

```ruby
# Writes to out.jpg
_, s = Mmozjpeg::Cjpeg.optimize(infile: "./spec/test.jpg", outfile: "out.jpg", quality: 80)
```

`supported?` returns whether `cjpeg` of mozjpeg can be run.

```ruby
Mmozjpeg::Cjpeg.supported? # => true
```

### Options

| Option | cjpeg | Description |
| --- | --- | --- |
| `infile` | `inputfile` | Input file (required). JPEG, BMP, PPM, PNG or Targa |
| `outfile` | `-outfile` | Output file |
| `quality` | `-quality` | 0-100, or `"N,N"` for luma and chroma |
| `grayscale` | `-grayscale` | Create a monochrome JPEG file. Can't be used with `rgb` |
| `rgb` | `-rgb` | Create an RGB JPEG file |
| `optimize` | `-optimize` | Optimize the Huffman table (enabled by default) |
| `progressive` | `-progressive` | Create a progressive JPEG file (enabled by default) |
| `baseline` | `-baseline` | Create a baseline JPEG file |
| `targa` | `-targa` | The input file is Targa format |
| `revert` | `-revert` | Revert to the standard defaults instead of the mozjpeg defaults |
| `fastcrush` | `-fastcrush` | Disable progressive scan optimization |
| `dc_scan_opt` | `-dc-scan-opt` | DC scan optimization mode (0-2) |
| `notrellis` | `-notrellis` | Disable trellis optimization |
| `trellis_dc` | `-trellis-dc` | Enable trellis optimization of DC coefficients (enabled by default) |
| `notrellis_dc` | `-notrellis-dc` | Disable trellis optimization of DC coefficients. Can't be used with `trellis_dc` |
| `tune` | `-tune-*` | `"psnr"`, `"hvs-psnr"` (default), `"ssim"` or `"ms-ssim"` |
| `noovershoot` | `-noovershoot` | Disable black-on-white deringing via overshoot |
| `nojfif` | `-nojfif` | Do not write the JFIF header (mozjpeg 4) |
| `arithmetic` | `-arithmetic` | Use arithmetic coding. cjpeg fails if it was built without it, as Homebrew does |
| `dct` | `-dct` | `"int"` (default), `"fast"` or `"float"` |
| `quant_baseline` | `-quant-baseline` | Use 8-bit quantization table entries |
| `quant_table` | `-quant-table` | Predefined quantization table (0-8) |
| `icc` | `-icc` | File of the ICC profile to embed (mozjpeg 4) |
| `restart` | `-restart` | Restart interval in rows (0-65535), or in blocks with `B` such as `"8B"` |
| `smooth` | `-smooth` | Strength of smoothing dithered input (0-100) |
| `maxmemory` | `-maxmemory` | Maximum memory to use in kbytes, or in mbytes with `M` such as `"64M"` |
| `report` | `-report` | Report compression progress to the standard error (mozjpeg 4) |
| `strict` | `-strict` | Treat all warnings as fatal (mozjpeg 4) |
| `verbose`, `debug` | `-verbose`, `-debug` | Emit debug output to the standard error |
| `qtables` | `-qtables` | File of the quantization tables |
| `qslots` | `-qslots` | Quantization table of each component (0-3), such as `"0,1,1"` |
| `sample` | `-sample` | Sampling factors of each component (1-4), such as `"2x2,1x1,1x1"` |
| `scans` | `-scans` | File of the scan script |

Combinations that can't be used and values out of range raise `ArgumentError`. cjpeg of mozjpeg 3 fails with the options marked mozjpeg 4.

`-version` and `-memdst` aren't supported, because they don't produce an image.

## Development

After checking out the repo, run `bin/setup` to install dependencies. Then, run `rake spec` to run the tests. You can also run `bin/console` for an interactive prompt that will allow you to experiment.

To install this gem onto your local machine, run `bundle exec rake install`. To release a new version, update the version number in `version.rb`, and then run `bundle exec rake release`, which will create a git tag for the version, push git commits and tags, and push the `.gem` file to [rubygems.org](https://rubygems.org).

## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/masoo/mmozjpeg.


## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
