Pod::Spec.new do |s|
  s.name             = 'masjid_live'
  s.version          = '1.0.0'
  s.summary          = 'Live Activity for Masjid Translate'
  s.description      = 'Shows the current translated sentence on the lock screen and Dynamic Island.'
  s.homepage         = 'https://www774475437-svg.github.io/masjid-translate/'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Abu Abdulrahman Al-Athari' => 'www774475437-svg@users.noreply.github.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '16.0'
  s.swift_version    = '5.0'
  s.frameworks       = 'ActivityKit'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
