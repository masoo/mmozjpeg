require "mmozjpeg/version"
require "open3"
require "securerandom"
require "tmpdir"

module Mmozjpeg
  class Error < StandardError; end

  class Cjpeg
    DCT_METHODS = %w[int fast float].freeze
    TUNINGS = %w[psnr hvs-psnr ssim ms-ssim].freeze

    class << self
      # Whether cjpeg of mozjpeg exists or not?
      # @return [Boolean] true if "cjpeg" exists and is the one of mozjpeg, false otherwise
      def supported?
        o, s = Open3.capture2e("cjpeg", "-version")
        s.success? && o.include?("mozjpeg")
      rescue SystemCallError
        false
      end

      # Compress an image with cjpeg of mozjpeg.
      #
      # Without +outfile+, the compressed image is returned as a String.
      # With it, the image is written to the file instead, replacing an existing one.
      #
      # +icc+, +report+, +strict+ and +nojfif+ require mozjpeg 4. cjpeg of mozjpeg 3
      # fails with them.
      #
      # @param infile [String, Pathname] input file (JPEG, BMP, PPM, PNG or Targa)
      # @param outfile [String, Pathname] output file
      # @param quality [Numeric, String] 0-100, or "N,N" for luma and chroma
      # @param grayscale [Boolean] create a monochrome JPEG file
      # @param rgb [Boolean] create an RGB JPEG file
      # @param optimize [Boolean] optimize the Huffman table (enabled by default)
      # @param progressive [Boolean] create a progressive JPEG file (enabled by default)
      # @param baseline [Boolean] create a baseline JPEG file
      # @param targa [Boolean] the input file is Targa format
      # @param revert [Boolean] revert to the standard defaults instead of the mozjpeg defaults
      # @param fastcrush [Boolean] disable progressive scan optimization
      # @param dc_scan_opt [Integer] DC scan optimization mode (0-2)
      # @param notrellis [Boolean] disable trellis optimization
      # @param trellis_dc [Boolean] enable trellis optimization of DC coefficients (enabled by default)
      # @param notrellis_dc [Boolean] disable trellis optimization of DC coefficients
      # @param tune [String, Symbol] "psnr", "hvs-psnr" (default), "ssim" or "ms-ssim"
      # @param noovershoot [Boolean] disable black-on-white deringing via overshoot
      # @param nojfif [Boolean] do not write the JFIF header
      # @param arithmetic [Boolean] use arithmetic coding
      # @param dct [String, Symbol] "int" (default), "fast" or "float"
      # @param quant_baseline [Boolean] use 8-bit quantization table entries
      # @param quant_table [Integer] predefined quantization table (0-8)
      # @param icc [String, Pathname] file of the ICC profile to embed
      # @param restart [Integer, String] restart interval in rows (0-65535), or in blocks with "B" such as "8B"
      # @param smooth [Integer] strength of smoothing dithered input (0-100)
      # @param maxmemory [Integer, String] maximum memory to use in kbytes, or in mbytes with "M" such as "64M"
      # @param report [Boolean] report compression progress to the standard error
      # @param strict [Boolean] treat all warnings as fatal
      # @param verbose [Boolean] emit debug output to the standard error
      # @param debug [Boolean] same as verbose. With both, the output is more detailed
      # @param qtables [String, Pathname] file of the quantization tables
      # @param qslots [Integer, String] quantization table of each component (0-3), such as "0,1,1"
      # @param sample [String] sampling factors of each component (1-4), such as "2x2,1x1,1x1"
      # @param scans [String, Pathname] file of the scan script
      # @return [Array(String, Process::Status)] standard output and exit status of cjpeg
      # @raise [ArgumentError] if the options can't be combined or a value is out of range
      # @raise [SystemCallError] if the output file can't be written
      def optimize(infile:, outfile: nil, quality: nil, grayscale: nil, rgb: nil,
        optimize: nil, progressive: nil, baseline: nil, targa: nil, revert: nil,
        fastcrush: nil, dc_scan_opt: nil, notrellis: nil, trellis_dc: nil, notrellis_dc: nil,
        tune: nil, noovershoot: nil, nojfif: nil, arithmetic: nil, dct: nil,
        quant_baseline: nil, quant_table: nil, icc: nil, restart: nil, smooth: nil,
        maxmemory: nil, report: nil, strict: nil, verbose: nil, debug: nil,
        qtables: nil, qslots: nil, sample: nil, scans: nil)
        raise ArgumentError, "grayscale and rgb can't be used together" if grayscale && rgb
        raise ArgumentError, "trellis_dc and notrellis_dc can't be used together" if trellis_dc && notrellis_dc

        # cjpeg applies the switches in order, and -revert resets the ones before it.
        args = ["cjpeg"]
        args << "-revert" if revert
        args << "-grayscale" if grayscale
        args << "-rgb" if rgb
        args << "-baseline" if baseline
        args << "-progressive" if progressive
        args << "-optimize" if optimize
        args << "-arithmetic" if arithmetic
        args << "-targa" if targa
        args << "-fastcrush" if fastcrush
        args << "-notrellis" if notrellis
        args << "-trellis-dc" if trellis_dc
        args << "-notrellis-dc" if notrellis_dc
        args << "-noovershoot" if noovershoot
        args << "-nojfif" if nojfif
        args << "-quant-baseline" if quant_baseline
        args << "-report" if report
        args << "-strict" if strict
        args << "-verbose" if verbose
        args << "-debug" if debug
        args << "-tune-#{parse_choice(:tune, tune, TUNINGS)}" unless tune.nil?
        args.push("-quant-table", parse_integer(:quant_table, quant_table, 0..8).to_s) unless quant_table.nil?
        args.push("-dc-scan-opt", parse_integer(:dc_scan_opt, dc_scan_opt, 0..2).to_s) unless dc_scan_opt.nil?
        args.push("-dct", parse_choice(:dct, dct, DCT_METHODS)) unless dct.nil?
        args.push("-quality", parse_quality(quality)) unless quality.nil?
        args.push("-smooth", parse_integer(:smooth, smooth, 0..100).to_s) unless smooth.nil?
        args.push("-restart", parse_restart(restart)) unless restart.nil?
        args.push("-maxmemory", parse_maxmemory(maxmemory)) unless maxmemory.nil?
        args.push("-qslots", parse_qslots(qslots)) unless qslots.nil?
        args.push("-sample", parse_sample(sample)) unless sample.nil?
        # Absolute paths keep names such as "-version" from being parsed as switches.
        args.push("-icc", File.absolute_path(icc)) unless icc.nil?
        args.push("-qtables", File.absolute_path(qtables)) unless qtables.nil?
        args.push("-scans", File.absolute_path(scans)) unless scans.nil?

        if outfile.nil?
          Open3.capture2(*args, File.absolute_path(infile))
        else
          write_file(args, File.absolute_path(infile), File.absolute_path(outfile))
        end
      end

      private

      # cjpeg truncates the output file before it reads the input file, and follows
      # a symbolic link placed there. Let it write into a private directory, then put
      # the file in place only if it succeeds.
      def write_file(args, infile, path)
        Dir.mktmpdir("mmozjpeg") do |dir|
          work = File.join(dir, "out.jpg")
          result = Open3.capture2(*args, "-outfile", work, infile)
          install(work, path) if result[1].success? && File.exist?(work)
          result
        end
      end

      # O_EXCL never follows a symbolic link, and rename replaces one instead of following it.
      def install(work, path)
        temp = File.join(File.dirname(path), ".#{File.basename(path)}.#{SecureRandom.hex(8)}.tmp")
        File.open(temp, File::WRONLY | File::CREAT | File::EXCL | File::BINARY, 0o666) do |file|
          IO.copy_stream(work, file)
          file.close
          File.rename(temp, path)
        rescue SystemCallError
          File.unlink(temp)
          raise
        end
      end

      # cjpeg converts some numbers with atoi and clamps others silently, so values
      # out of range can be accepted. Check them here.
      def parse_integer(name, value, range)
        integer = value.is_a?(Integer) ? value : Integer(value.to_s, 10)
        raise ArgumentError, "#{name} must be in #{range}" unless range.cover?(integer)
        integer
      end

      def parse_choice(name, value, choices)
        string = value.to_s
        raise ArgumentError, "#{name} must be one of #{choices.join(", ")}" unless choices.include?(string)
        string
      end

      # "N[,N,...]", where N is in 0..100
      def parse_quality(value)
        numbers = value.to_s.split(",", -1)
        valid = (1..4).cover?(numbers.size) && numbers.all? do |n|
          n.match?(/\A\d{1,3}(\.\d+)?\z/) && n.to_f <= 100
        end
        raise ArgumentError, "quality must be \"N[,N,...]\" with numbers in 0..100" unless valid
        numbers.join(",")
      end

      # "N" for rows or "NB" for blocks, where N is in 0..65535
      def parse_restart(value)
        match = /\A(\d{1,5})([bB])?\z/.match(value.to_s)
        unless match && match[1].to_i <= 65535
          raise ArgumentError, "restart must be \"N\" or \"NB\" with N in 0..65535"
        end
        match[0]
      end

      # "N" for kbytes or "NM" for mbytes
      def parse_maxmemory(value)
        match = /\A\d{1,9}[mM]?\z/.match(value.to_s)
        raise ArgumentError, "maxmemory must be \"N\" or \"NM\" with a positive number N" unless match && value.to_s.to_i > 0
        match[0]
      end

      # "N[,N,...]", where N is in 0..3
      def parse_qslots(value)
        string = value.to_s
        raise ArgumentError, "qslots must be \"N[,N,...]\" with numbers in 0..3" unless string.match?(/\A[0-3](,[0-3]){0,9}\z/)
        string
      end

      # "HxV[,HxV,...]", where H and V are in 1..4
      def parse_sample(value)
        string = value.to_s
        unless string.match?(/\A[1-4][xX][1-4](,[1-4][xX][1-4]){0,9}\z/)
          raise ArgumentError, "sample must be \"HxV[,HxV,...]\" with numbers in 1..4"
        end
        string
      end
    end
  end
end
