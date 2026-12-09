#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint jk_bottom_navigation.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'jk_bottom_navigation'
  s.version          = '1.0.3'
  s.summary          = 'Native lens-style bottom tab bar (SwiftUI).'
  s.description      = <<-DESC
Native lens-style floating bottom tab bar rendered with SwiftUI (Liquid Glass on iOS 26).
                       DESC
  s.homepage         = 'https://github.com/juncook/jk_bottom_navigation'
  s.license          = { :type => 'MIT', :file => '../LICENSE' }
  s.author           = { 'juncook' => 'https://github.com/juncook' }
  s.source           = { :path => '.' }
  s.source_files = 'jk_bottom_navigation/Sources/jk_bottom_navigation/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.9'

  # If your plugin requires a privacy manifest, for example if it uses any
  # required reason APIs, update the PrivacyInfo.xcprivacy file to describe your
  # plugin's privacy impact, and then uncomment this line. For more information,
  # see https://developer.apple.com/documentation/bundleresources/privacy_manifest_files
  # s.resource_bundles = {'jk_bottom_navigation_privacy' => ['jk_bottom_navigation/Sources/jk_bottom_navigation/PrivacyInfo.xcprivacy']}
end
