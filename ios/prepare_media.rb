# Run once before pod install for a local checkout. Download only pinned
# upstream artifacts, never an executable installer. No network at runtime.
require 'digest'
require 'tmpdir'
require 'fileutils'

checks = {
  'ffmpegkit' => 'bb6ed724fb60dd65120944d8dd8e5f53d50c08c5c72e910e1a705552707a91fa',
  'libavcodec' => 'f8ba479a607b6fa9bd04e5adc6e08bbb0e5ce182c02dd41f74b0d34f1f590aa0',
  'libavdevice' => '31f81cbb7d42ad98c5e805be471faa01645fd4c084b0761fc8fc5877078dfdf6',
  'libavfilter' => '6ac317da76b0101fa8cd45a738ab8f705c70e6bd8f2545c4ad25f5fa4b36bfa7',
  'libavformat' => 'a515bfe174ec9049aa67a3d0e134050eb5c1ff65b42b1f302a7f3154fa656424',
  'libavutil' => '95f31d321a7281b662eaff3d26aad447346b1602eeb64fec7ef6d7e7fdc8617b',
  'libswresample' => 'b70a23e79bd3adf186d3afad9d412edd785cda091e898778387e29584aa4c36e',
  'libswscale' => '72b50b79625edde0937a3b4fe8ce6781caa5cf5a81ded9fa2829f5a75a2c6afc',
}
dest = File.join(__dir__, 'MediaFrameworks')
FileUtils.mkdir_p(dest)
checks.each do |name, digest|
  folder = "#{name}.xcframework"
  target = File.join(dest, folder)
  stamp = File.join(dest, "#{name}.sha256")
  next if File.file?(File.join(target,'Info.plist')) && File.file?(stamp) && File.read(stamp) == digest
  Dir.mktmpdir('badge-', dest) do |tmp|
    url = "https://github.com/sk3llo/ffmpeg_kit_flutter/releases/download/9.1-min/#{folder}.zip"
    cached = File.expand_path("~/Library/Caches/org.swift.swiftpm/artifacts/#{url.gsub(/[^a-z0-9]/i,'_')}")
    file = cached
    unless File.file?(file) && Digest::SHA256.file(file).hexdigest == digest
      file = File.join(tmp, 'bundle.zip')
      abort "Download failed for #{name}" unless system('curl','-fsSL','--retry','3',url,'-o',file)
      abort "Invalid checksum for #{name}" unless Digest::SHA256.file(file).hexdigest == digest
    end
    abort "Cannot unpack #{name}" unless system('ditto','-x','-k',file,tmp)
    source = File.join(tmp,folder)
    abort "Missing #{folder}" unless File.file?(File.join(source,'Info.plist'))
    FileUtils.mv(target, File.join(tmp, 'previous')) if File.exist?(target)
    FileUtils.mv(source, target)
    File.write(stamp,digest)
  end
end
