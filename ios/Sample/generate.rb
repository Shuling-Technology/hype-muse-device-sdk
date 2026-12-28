# Run once from this directory with CocoaPods' xcodeproj Ruby gem.
require 'xcodeproj'
project = Xcodeproj::Project.new('BadgeSwift.xcodeproj')
app = project.new_target(:application, 'BadgeSwift', :ios, '15.0')
tests = project.new_target(:unit_test_bundle, 'BadgeTests', :ios, '15.0')
tests.add_dependency(app)
privacy = project.main_group.new_file('../InfoPlist.xcstrings')
privacy.last_known_file_type = 'text.json.xcstrings'
app.resources_build_phase.add_file_reference(privacy)
{app => 'Demo.swift', tests => 'Tests.swift'}.each do |target, source|
  target.source_build_phase.add_file_reference(project.main_group.new_file(source))
  target.build_configurations.each do |config|
    s = config.build_settings
    s['PRODUCT_BUNDLE_IDENTIFIER'] = "com.hypemuse.sdk.#{target.name}"
    s['SWIFT_VERSION'] = '5.0'
    s['GENERATE_INFOPLIST_FILE'] = 'YES'
    s['CODE_SIGN_STYLE'] = 'Automatic'
    s['TARGETED_DEVICE_FAMILY'] = '1,2'
    s['IPHONEOS_DEPLOYMENT_TARGET'] = '15.0'
    if target == app
      s['INFOPLIST_KEY_NSBluetoothAlwaysUsageDescription'] = 'Send selected art to your badge over Bluetooth.'
      s['INFOPLIST_KEY_NSCameraUsageDescription'] = 'Scan a Pixel Badge code.'
      s['INFOPLIST_KEY_UILaunchScreen_Generation'] = 'YES'
      s['INFOPLIST_KEY_UIApplicationSceneManifest_Generation'] = 'YES'
      s['OTHER_LDFLAGS'] = '$(inherited) -ObjC'
    else
      s['TEST_HOST'] = '$(BUILT_PRODUCTS_DIR)/BadgeSwift.app/BadgeSwift'
      s['BUNDLE_LOADER'] = '$(TEST_HOST)'
    end
  end
end
project.save
scheme = Xcodeproj::XCScheme.new
scheme.configure_with_targets(app, tests)
scheme.save_as(project.path, 'BadgeSwift', true)
