# يضيف إلى مشروع الآيفون إضافة «النشاط المباشر»: الجملة الحالية على شاشة القفل والجزيرة الديناميكية.
require 'xcodeproj'
require 'fileutils'

team = ENV['APPLE_TEAM_ID'].to_s
profile = ENV['LIVE_PROFILE'].to_s
bid = ENV['LIVE_BUNDLE_ID'] || 'com.abualathari.masjidTranslate.Live'
name = File.read('pubspec.yaml')[/^version:\s*([0-9.]+)/, 1] || '1.0.0'
num = (100 + ENV['GITHUB_RUN_NUMBER'].to_i).to_s

proj = Xcodeproj::Project.open('ios/Runner.xcodeproj')
app = proj.targets.find { |t| t.name == 'Runner' }
raise 'no Runner target' unless app

FileUtils.mkdir_p('ios/MasjidLive')
Dir.glob('tool/ios_ext/Live/*').each { |f| FileUtils.cp(f, 'ios/MasjidLive') }

w = proj.new_target(:app_extension, 'MasjidLive', :ios, '16.2')
g = proj.main_group.new_group('MasjidLive', 'MasjidLive')
w.add_file_references([g.new_file('MasjidLive.swift')])
g.new_file('Info.plist')
w.add_system_framework('WidgetKit')
w.add_system_framework('SwiftUI')
w.add_system_framework('ActivityKit')
w.build_configurations.each do |c|
  s = c.build_settings
  s['PRODUCT_BUNDLE_IDENTIFIER'] = bid
  s['INFOPLIST_FILE'] = 'MasjidLive/Info.plist'
  s['PRODUCT_NAME'] = 'MasjidLive'
  s['TARGETED_DEVICE_FAMILY'] = '1'
  s['IPHONEOS_DEPLOYMENT_TARGET'] = '16.2'
  s['SWIFT_VERSION'] = '5.0'
  s['GENERATE_INFOPLIST_FILE'] = 'NO'
  s['SKIP_INSTALL'] = 'YES'
  s['MARKETING_VERSION'] = name
  s['CURRENT_PROJECT_VERSION'] = num
  s['FLUTTER_BUILD_NAME'] = name
  s['FLUTTER_BUILD_NUMBER'] = num
  s['LD_RUNPATH_SEARCH_PATHS'] = ['$(inherited)', '@executable_path/Frameworks', '@executable_path/../../Frameworks']
  s['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  s['DEVELOPMENT_TEAM'] = team unless team.empty?
  if !team.empty? && !profile.empty?
    s['CODE_SIGN_STYLE'] = 'Manual'
    s['CODE_SIGN_IDENTITY[sdk=iphoneos*]'] = 'Apple Distribution'
    s['PROVISIONING_PROFILE_SPECIFIER'] = profile
  else
    s['CODE_SIGNING_ALLOWED'] = 'NO'
  end
end
app.add_dependency(w)
embed = app.new_copy_files_build_phase('Embed App Extensions')
embed.dst_subfolder_spec = '13'
bf = embed.add_file_reference(w.product_reference, true)
bf.settings = { 'ATTRIBUTES' => ['RemoveHeadersOnCopy'] }
# النسخ قبل خطوات فلاتر التي توقّع التطبيق
app.build_phases.delete(embed)
i = app.build_phases.index { |p| p.respond_to?(:name) && p.name.to_s.include?('Thin Binary') } || app.build_phases.length
app.build_phases.insert(i, embed)
proj.save
puts "live activity extension added (#{bid}, #{name} (#{num}))"
