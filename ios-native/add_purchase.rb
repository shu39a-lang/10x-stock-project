# v1.3: Capacitor が作った Xcode プロジェクトに、アプリ内購入の Swift ファイルを足す
require 'xcodeproj'
path = 'ios/App/App.xcodeproj'
project = Xcodeproj::Project.open(path)
target = project.targets.find { |t| t.name == 'App' }
group = project.main_group.find_subpath('App', false)
%w[TenxStorePlugin.swift MainViewController.swift].each do |name|
  next if group.files.any? { |f| f.path == name }
  ref = group.new_reference(name)
  target.source_build_phase.add_file_reference(ref)
end
unless target.frameworks_build_phase.files_references.any? { |f| f.path.to_s.include?('StoreKit') }
  target.add_system_framework('StoreKit')
end
# AppTransaction(前に買った人の確認)は iOS 16 から使える
target.build_configurations.each { |c| c.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '16.0' }
project.save
puts 'added purchase files'
