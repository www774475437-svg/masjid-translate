# Adds ios/Runner/<lang>.lproj/InfoPlist.strings (written by patch_ios.py) to the Runner target,
# so the app's name under its icon and the permission texts follow the phone's language.
require 'xcodeproj'

proj = Xcodeproj::Project.open('ios/Runner.xcodeproj')
target = proj.targets.find { |t| t.name == 'Runner' }
runner = proj.main_group.children.find { |g| g.respond_to?(:path) && g.path == 'Runner' } || proj.main_group['Runner']
langs = Dir.glob('ios/Runner/*.lproj/InfoPlist.strings').map { |p| File.basename(File.dirname(p), '.lproj') }.sort

variant = runner.children.find { |c| c.isa == 'PBXVariantGroup' && c.name == 'InfoPlist.strings' }
unless variant
  variant = proj.new(Xcodeproj::Project::Object::PBXVariantGroup)
  variant.name = 'InfoPlist.strings'
  variant.source_tree = '<group>'
  runner.children << variant
  target.resources_build_phase.add_file_reference(variant)
end
langs.each do |l|
  next if variant.children.any? { |f| f.name == l }
  ref = proj.new(Xcodeproj::Project::Object::PBXFileReference)
  ref.name = l
  ref.path = "#{l}.lproj/InfoPlist.strings"
  ref.source_tree = '<group>'
  ref.last_known_file_type = 'text.plist.strings'
  variant.children << ref
end
proj.root_object.known_regions = (proj.root_object.known_regions + langs + ['Base']).uniq
proj.save
puts "InfoPlist.strings languages: #{langs.join(' ')}"
