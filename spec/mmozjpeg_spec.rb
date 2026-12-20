require "fileutils"
require "tmpdir"

RSpec.describe Mmozjpeg do
  it "has a version number" do
    expect(Mmozjpeg::VERSION).not_to be nil
  end

  describe "Mmozjpeg::Cjpeg.supported?" do
    it "returns true when cjpeg of mozjpeg runs" do
      expect(Mmozjpeg::Cjpeg.supported?).to be(true)
    end

    it "returns false when cjpeg doesn't exist" do
      allow(Open3).to receive(:capture2e).and_raise(Errno::ENOENT)
      expect(Mmozjpeg::Cjpeg.supported?).to be(false)
    end

    it "returns false when cjpeg fails" do
      status = instance_double(Process::Status, success?: false)
      allow(Open3).to receive(:capture2e).and_return(["mozjpeg version 4.1.5", status])
      expect(Mmozjpeg::Cjpeg.supported?).to be(false)
    end

    it "returns false when cjpeg isn't the one of mozjpeg" do
      status = instance_double(Process::Status, success?: true)
      allow(Open3).to receive(:capture2e).and_return(["libjpeg-turbo version 3.0.1 (build 20240101)", status])
      expect(Mmozjpeg::Cjpeg.supported?).to be(false)
    end
  end

  describe "Mmozjpeg::Cjpeg.optimize" do
    let(:infile) { File.absolute_path("./spec/test.jpg") }
    let(:jpeg_signature) { "\xFF\xD8\xFF".b }

    # icc, report, strict and nojfif were added in mozjpeg 4.
    def self.mozjpeg_major
      @mozjpeg_major ||= Open3.capture2e("cjpeg", "-version").first[/mozjpeg version (\d+)/, 1].to_i
    end

    # Arithmetic coding can be disabled when mozjpeg is built, as Homebrew does.
    def self.arithmetic?
      return @arithmetic unless @arithmetic.nil?
      @arithmetic = !Open3.capture2e("cjpeg", "-arithmetic", "-version").first.include?("not supported")
    end

    def optimize(**options)
      Mmozjpeg::Cjpeg.optimize(infile: infile, **options)
    end

    # The arguments passed to cjpeg
    def args_for(**options)
      args = nil
      status = instance_double(Process::Status, success?: false)
      allow(Open3).to receive(:capture2) do |*a|
        args = a
        ["", status]
      end
      optimize(**options)
      args
    end

    # The frame header: [marker, number of components]
    def frame(jpeg)
      jpeg = jpeg.b
      pos = 2
      while pos < jpeg.bytesize
        marker = jpeg.getbyte(pos + 1)
        length = jpeg[pos + 2, 2].unpack1("n")
        return [marker, jpeg.getbyte(pos + 9)] if [0xC0, 0xC1, 0xC2, 0xC9, 0xCA].include?(marker)
        pos += 2 + length
      end
    end

    it "works without options" do
      o, s = optimize
      expect(s.exitstatus).to eq(0)
      expect(o.b).to start_with(jpeg_signature)
      expect(args_for).to eq(["cjpeg", infile])
    end

    {
      {grayscale: true} => ["-grayscale"],
      {rgb: true} => ["-rgb"],
      {optimize: true} => ["-optimize"],
      {progressive: true} => ["-progressive"],
      {baseline: true} => ["-baseline"],
      {revert: true} => ["-revert"],
      {fastcrush: true} => ["-fastcrush"],
      {notrellis: true} => ["-notrellis"],
      {trellis_dc: true} => ["-trellis-dc"],
      {notrellis_dc: true} => ["-notrellis-dc"],
      {noovershoot: true} => ["-noovershoot"],
      {arithmetic: true} => ["-arithmetic"],
      {quant_baseline: true} => ["-quant-baseline"],
      {tune: "psnr"} => ["-tune-psnr"],
      {tune: "hvs-psnr"} => ["-tune-hvs-psnr"],
      {tune: :ssim} => ["-tune-ssim"],
      {tune: "ms-ssim"} => ["-tune-ms-ssim"],
      {dct: "int"} => ["-dct", "int"],
      {dct: :fast} => ["-dct", "fast"],
      {dct: "float"} => ["-dct", "float"],
      {dc_scan_opt: 2} => ["-dc-scan-opt", "2"],
      {quant_table: 2} => ["-quant-table", "2"],
      {quality: 80} => ["-quality", "80"],
      {quality: "50,80"} => ["-quality", "50,80"],
      {quality: 75.5} => ["-quality", "75.5"],
      {smooth: 10} => ["-smooth", "10"],
      {restart: 4} => ["-restart", "4"],
      {restart: "8B"} => ["-restart", "8B"],
      {maxmemory: 100_000} => ["-maxmemory", "100000"],
      {maxmemory: "100M"} => ["-maxmemory", "100M"],
      {qslots: "0,1,1"} => ["-qslots", "0,1,1"],
      {qslots: 0} => ["-qslots", "0"],
      {sample: "2x2,1x1,1x1"} => ["-sample", "2x2,1x1,1x1"]
    }.each do |options, switches|
      it "supports #{options}" do
        expect(args_for(**options)).to eq(["cjpeg", *switches, infile])

        skip "requires arithmetic coding" if options[:arithmetic] && !self.class.arithmetic?
        RSpec::Mocks.space.proxy_for(Open3).reset
        o, s = optimize(**options)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to start_with(jpeg_signature)
      end
    end

    {
      {strict: true} => ["-strict"],
      {nojfif: true} => ["-nojfif"]
    }.each do |options, switches|
      it "supports #{options} with mozjpeg 4" do
        expect(args_for(**options)).to eq(["cjpeg", *switches, infile])

        skip "requires mozjpeg 4" if self.class.mozjpeg_major < 4
        RSpec::Mocks.space.proxy_for(Open3).reset
        o, s = optimize(**options)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to start_with(jpeg_signature)
      end
    end

    it "supports report with mozjpeg 4" do
      expect(args_for(report: true)).to eq(["cjpeg", "-report", infile])

      skip "requires mozjpeg 4" if self.class.mozjpeg_major < 4
      RSpec::Mocks.space.proxy_for(Open3).reset
      o, s = nil
      # Keep the thousands of progress lines out of the test log.
      expect { o, s = optimize(report: true) }.to output(/Pass \d+\/\d+/).to_stderr_from_any_process
      expect(s.exitstatus).to eq(0)
      expect(o.b).to start_with(jpeg_signature)
    end

    it "supports verbose and debug" do
      expect(args_for(verbose: true)).to eq(["cjpeg", "-verbose", infile])
      expect(args_for(debug: true)).to eq(["cjpeg", "-debug", infile])
    end

    it "keeps the debug output out of the image" do
      plain, _ = optimize
      expect { @o, @s = optimize(verbose: true) }.to output(/mozjpeg version/).to_stderr_from_any_process
      expect(@s.exitstatus).to eq(0)
      expect(@o).to eq(plain)
    end

    it "does not pass false options" do
      args = args_for(grayscale: false, rgb: false, optimize: false, progressive: false, baseline: false,
        targa: false, revert: false, fastcrush: false, notrellis: false, trellis_dc: false,
        notrellis_dc: false, noovershoot: false, nojfif: false, arithmetic: false,
        quant_baseline: false, report: false, strict: false, verbose: false, debug: false)
      expect(args).to eq(["cjpeg", infile])
    end

    it "puts revert first, because cjpeg resets the switches before it" do
      args = args_for(quality: 80, grayscale: true, revert: true)
      expect(args).to eq(["cjpeg", "-revert", "-grayscale", "-quality", "80", infile])
    end

    it "lets quant_table override the table of tune" do
      args = args_for(quant_table: 0, tune: "ssim")
      expect(args).to eq(["cjpeg", "-tune-ssim", "-quant-table", "0", infile])
    end

    it "creates a monochrome image with grayscale" do
      o, _ = optimize(grayscale: true)
      expect(frame(o).last).to eq(1)
    end

    it "creates a progressive image by default and a baseline one with baseline" do
      o, _ = optimize
      expect(frame(o).first).to eq(0xC2)

      o, _ = optimize(baseline: true)
      expect(frame(o).first).to eq(0xC0)
    end

    it "uses arithmetic coding with arithmetic" do
      skip "requires arithmetic coding" unless self.class.arithmetic?
      o, _ = optimize(arithmetic: true)
      expect(frame(o).first).to eq(0xCA)
    end

    it "makes the image smaller with a lower quality" do
      high, _ = optimize(quality: 90)
      low, _ = optimize(quality: 30)
      expect(low.bytesize).to be < high.bytesize
    end

    it "rejects invalid combinations" do
      expect { optimize(grayscale: true, rgb: true) }.to raise_error(ArgumentError)
      expect { optimize(trellis_dc: true, notrellis_dc: true) }.to raise_error(ArgumentError)
    end

    it "rejects options that don't return an image" do
      expect { optimize(version: true) }.to raise_error(ArgumentError)
      expect { optimize(memdst: true) }.to raise_error(ArgumentError)
    end

    {
      quality: [101, -1, "", "50,", ",50", "50abc", "50-80", "1,2,3,4,5", "99999999999", "80 -outfile x", nil.to_a],
      smooth: [-1, 101, "abc", 1.5],
      restart: [-1, 65536, "5X", "B", ""],
      maxmemory: [0, -1, "1G", "", "M"],
      dct: ["foo", "", "int -version"],
      tune: ["foo", "", "ssim -version"],
      dc_scan_opt: [-1, 3, "x"],
      quant_table: [-1, 9, "x"],
      qslots: [4, -1, "0,", "0,4", "a", ""],
      sample: ["5x1", "0x1", "2x2,", "2", "2x", "2x2;1x1", ""]
    }.each do |name, values|
      values.each do |value|
        it "rejects #{name}: #{value.inspect}" do
          expect { optimize(name => value) }.to raise_error(ArgumentError)
        end
      end
    end

    it "returns a failed status when infile isn't an image" do
      o, s = nil
      expect { o, s = Mmozjpeg::Cjpeg.optimize(infile: "./README.md") }.to output.to_stderr_from_any_process
      expect(s.success?).to be(false)
      expect(o).to eq("")
    end

    context "with files in a temporary directory" do
      around do |example|
        Dir.mktmpdir do |dir|
          # Dir.pwd resolves symbolic links, and the temporary directory of macOS is one.
          @dir = File.realpath(dir)
          FileUtils.cp("./spec/test.jpg", File.join(@dir, "in.jpg"))
          example.run
        end
      end

      let(:infile) { File.join(@dir, "in.jpg") }
      let(:out) { File.join(@dir, "out.jpg") }

      it "writes to outfile and returns no image" do
        o, s = optimize(outfile: out)
        expect(s.exitstatus).to eq(0)
        expect(o).to eq("")
        expect(File.binread(out)).to start_with(jpeg_signature)
        expect(Dir.children(@dir)).to contain_exactly("in.jpg", "out.jpg")
      end

      it "writes the same image as the one it returns" do
        o, _ = optimize(quality: 60)
        optimize(quality: 60, outfile: out)
        expect(File.binread(out) == o.b).to be(true)
      end

      it "replaces an existing file" do
        File.write(out, "old")
        _, s = optimize(outfile: out)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(jpeg_signature)
      end

      it "can replace infile" do
        before = File.size(infile)
        _, s = optimize(outfile: infile, quality: 50)
        expect(s.exitstatus).to eq(0)
        expect(File.binread(infile)).to start_with(jpeg_signature)
        expect(File.size(infile)).to be < before
      end

      it "keeps an existing file when cjpeg fails" do
        File.write(out, "old")
        File.write(infile, "not an image")
        s = nil
        expect { _, s = optimize(outfile: out) }.to output.to_stderr_from_any_process
        expect(s.success?).to be(false)
        expect(File.read(out)).to eq("old")
        expect(Dir.children(@dir)).to contain_exactly("in.jpg", "out.jpg")
      end

      it "replaces a symbolic link instead of writing to its target" do
        victim = File.join(@dir, "victim")
        File.write(victim, "keep")
        File.symlink(victim, out)

        _, s = optimize(outfile: out)
        expect(s.exitstatus).to eq(0)
        expect(File.read(victim)).to eq("keep")
        expect(File.symlink?(out)).to be(false)
        expect(File.binread(out)).to start_with(jpeg_signature)
      end

      it "raises SystemCallError when outfile can't be written" do
        expect { optimize(outfile: File.join(@dir, "missing", "out.jpg")) }.to raise_error(SystemCallError)
        FileUtils.mkdir(out)
        expect { optimize(outfile: out) }.to raise_error(SystemCallError)
        expect(Dir.children(@dir)).to contain_exactly("in.jpg", "out.jpg")
      end

      it "doesn't let cjpeg write into the directory of outfile" do
        args = args_for(outfile: out, quality: 80)
        expect(args[0..3]).to eq(["cjpeg", "-quality", "80", "-outfile"])
        expect(args[4]).to start_with("/")
        expect(File.dirname(args[4])).not_to eq(@dir)
        expect(args[5]).to eq(infile)
      end

      it "doesn't treat file names as switches" do
        FileUtils.cp(infile, File.join(@dir, "-version"))
        Dir.chdir(@dir) do
          o, s = Mmozjpeg::Cjpeg.optimize(infile: "-version")
          expect(s.exitstatus).to eq(0)
          expect(o.b).to start_with(jpeg_signature)

          _, s = Mmozjpeg::Cjpeg.optimize(infile: "in.jpg", outfile: "-verbose")
          expect(s.exitstatus).to eq(0)
          expect(File.binread(File.join(@dir, "-verbose"))).to start_with(jpeg_signature)

          args = args_for(infile: "-version", icc: "-a", qtables: "-b", scans: "-c")
          expect(args).to eq(["cjpeg", "-icc", "#{@dir}/-a", "-qtables", "#{@dir}/-b", "-scans", "#{@dir}/-c", "#{@dir}/-version"])
        end
      end

      it "accepts Pathname" do
        _, s = Mmozjpeg::Cjpeg.optimize(infile: Pathname(infile), outfile: Pathname(out))
        expect(s.exitstatus).to eq(0)
        expect(File.binread(out)).to start_with(jpeg_signature)
      end

      it "supports qtables" do
        tables = File.join(@dir, "qtables.txt")
        File.write(tables, (["16 " * 64] * 2).join("\n"))
        o, s = optimize(qtables: tables)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to start_with(jpeg_signature)
      end

      it "supports scans" do
        script = File.join(@dir, "scans.txt")
        File.write(script, "0,1,2: 0-0, 0, 0;\n0: 1-63, 0, 0;\n1: 1-63, 0, 0;\n2: 1-63, 0, 0;\n")
        o, s = optimize(scans: script)
        expect(s.exitstatus).to eq(0)
        expect(frame(o).first).to eq(0xC2)
      end

      it "supports targa" do
        targa = File.join(@dir, "in.tga")
        # An uncompressed 2x2 true-color image
        File.binwrite(targa, [0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 2, 0, 24, 0].pack("C*") + "\x80".b * 12)
        o, s = Mmozjpeg::Cjpeg.optimize(infile: targa, targa: true)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to start_with(jpeg_signature)
      end

      it "supports icc with mozjpeg 4" do
        profile = File.join(@dir, "profile.icc")
        File.binwrite(profile, "profile" * 20)
        expect(args_for(icc: profile)).to eq(["cjpeg", "-icc", profile, infile])

        skip "requires mozjpeg 4" if self.class.mozjpeg_major < 4
        RSpec::Mocks.space.proxy_for(Open3).reset
        o, s = optimize(icc: profile)
        expect(s.exitstatus).to eq(0)
        expect(o.b).to include("ICC_PROFILE".b)
      end
    end
  end
end
