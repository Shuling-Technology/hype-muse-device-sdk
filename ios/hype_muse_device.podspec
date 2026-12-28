Pod::Spec.new do |s|
  s.name = 'hype_muse_device'
  s.version = '0.3.0'
  s.summary = 'Hype Muse Pixel Badge Bluetooth transport'
  s.homepage = 'https://hype-muse.com/product/pixel-badge/'
  s.license = { :type => 'Proprietary', :file => '../LICENSE' }
  s.author = 'Shuling Technology'
  s.source = { :path => '.' }
  s.source_files = 'Classes/**/*.{h,m}', 'Core/*.{h,m}'
  s.public_header_files = 'Classes/HypeMuseDevicePlugin.h'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'
  s.vendored_frameworks = 'Frameworks/*.xcframework', 'MediaFrameworks/*.xcframework'
  s.libraries = 'z', 'bz2', 'c++', 'iconv'
  s.frameworks = 'CoreBluetooth', 'AudioToolbox', 'CoreMedia', 'UIKit'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
end
