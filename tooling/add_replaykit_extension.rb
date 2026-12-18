#!/usr/bin/env ruby
require 'xcodeproj'

project_path = 'ios/Runner.xcodeproj'
project = Xcodeproj::Project.open(project_path)
runner = project.targets.find { |target| target.name == 'Runner' }
abort 'Runner target was not found' unless runner

target_name = 'ScreenFlowBroadcast'
unless project.targets.any? { |target| target.name == target_name }
  extension = project.new_target(:app_extension, target_name, :ios, '13.0')
  extension.product_name = target_name
  extension.build_configurations.each do |config|
    settings = config.build_settings
    settings['PRODUCT_BUNDLE_IDENTIFIER'] = 'com.screenflow.screenflow.broadcast'
    settings['PRODUCT_NAME'] = target_name
    settings['SWIFT_VERSION'] = '5.0'
    settings['IPHONEOS_DEPLOYMENT_TARGET'] = '13.0'
    settings['TARGETED_DEVICE_FAMILY'] = '1,2'
    settings['GENERATE_INFOPLIST_FILE'] = 'NO'
    settings['INFOPLIST_FILE'] = 'ScreenFlowBroadcast/Info.plist'
    settings.delete('CODE_SIGN_ENTITLEMENTS')
    settings['INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription'] = 'ScreenFlow saves your screen recordings to Photos.'
    settings['SKIP_INSTALL'] = 'YES'
    settings['APPLICATION_EXTENSION_API_ONLY'] = 'YES'
  end

  group = project.main_group.find_subpath('ScreenFlowBroadcast', true)
  group.set_source_tree('<group>')
  group.path = 'ScreenFlowBroadcast'
  source = group.new_file('SampleHandler.swift')
  extension.source_build_phase.add_file_reference(source)
  group.new_file('Info.plist')
  group.new_file('ScreenFlowBroadcast.entitlements')

  runner.build_configurations.each do |config|
    config.build_settings.delete('CODE_SIGN_ENTITLEMENTS')
    config.build_settings['INFOPLIST_KEY_NSPhotoLibraryUsageDescription'] = 'ScreenFlow reads your saved recordings from Photos.'
  end

  embed_phase = runner.new_copy_files_build_phase('Embed App Extensions')
  embed_phase.dst_subfolder_spec = '13'
  build_file = embed_phase.add_file_reference(extension.product_reference)
  build_file.settings = { 'ATTRIBUTES' => ['CodeSignOnCopy', 'RemoveHeadersOnCopy'] }

  # Embed the ReplayKit extension before Flutter's Thin Binary phase.
  # Copying the .appex after Thin Binary creates an Xcode dependency cycle.
  thin_binary_phase = runner.build_phases.find { |phase| phase.display_name == 'Thin Binary' }
  abort 'Runner Thin Binary build phase was not found' unless thin_binary_phase

  runner.build_phases.delete(embed_phase)
  runner.build_phases.insert(runner.build_phases.index(thin_binary_phase), embed_phase)

  # Embed the ReplayKit extension before Flutter's Thin Binary phase.
  # Copying the .appex after Thin Binary creates an Xcode dependency cycle.
  thin_binary_phase = runner.build_phases.find { |phase| phase.display_name == 'Thin Binary' }
  abort 'Runner Thin Binary build phase was not found' unless thin_binary_phase

  runner.build_phases.delete(embed_phase)
  runner.build_phases.insert(runner.build_phases.index(thin_binary_phase), embed_phase)

  dependency = project.new(Xcodeproj::Project::Object::PBXTargetDependency)
  proxy = project.new(Xcodeproj::Project::Object::PBXContainerItemProxy)
  proxy.container_portal = project.root_object.uuid
  proxy.proxy_type = '1'
  proxy.remote_global_id_string = extension.uuid
  proxy.remote_info = extension.name
  dependency.name = extension.name
  dependency.target = extension
  dependency.target_proxy = proxy
  runner.dependencies << dependency
end

project.save
puts 'ReplayKit broadcast extension target configured.'
