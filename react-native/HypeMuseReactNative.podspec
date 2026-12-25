Pod::Spec.new do |s|
  s.name = 'HypeMuseReactNative'
  s.version = '0.2.0'
  s.summary = 'React Native adapter for the native Hype Muse Device SDK'
  s.homepage = 'https://hype-muse.com/product/pixel-badge/'
  s.license = { :type => 'Proprietary' }
  s.author = 'Shuling Technology'
  s.source = { :path => '.' }
  s.source_files = 'ios/*.{swift,m}'
  s.swift_version = '5.9'
  s.platform = :ios, '15.1'
  s.dependency 'React-Core'
  s.dependency 'HypeMuse', '0.2.0'
end
