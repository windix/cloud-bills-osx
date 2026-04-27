#!/usr/bin/env ruby
# Usage: ruby scripts/add_to_xcode.rb <relative-file-path> <target-name>
# Example: ruby scripts/add_to_xcode.rb CloudBills/CloudBills/Models.swift CloudBills
# Example: ruby scripts/add_to_xcode.rb CloudBills/CloudBillsTests/ModelsTests.swift CloudBillsTests
#
# Run from: CloudBills/ parent directory (the worktree root)

require 'xcodeproj'

file_path, target_name = ARGV
abort "Usage: ruby scripts/add_to_xcode.rb <file-path> <target-name>" unless file_path && target_name

project_path = 'CloudBills/CloudBills.xcodeproj'
abort "Project not found at #{project_path}" unless File.exist?(project_path)
abort "File not found at #{file_path}" unless File.exist?(file_path)

project = Xcodeproj::Project.open(project_path)

target = project.targets.find { |t| t.name == target_name }
abort "Target '#{target_name}' not found. Available: #{project.targets.map(&:name).join(', ')}" unless target

# Resolve the group from the file path
# e.g. CloudBills/CloudBills/Models.swift -> group 'CloudBills' inside main group 'CloudBills'
parts = file_path.split('/')  # ["CloudBills", "CloudBills", "Models.swift"]
filename = parts.last
group_path = parts[1..-2]     # ["CloudBills"] or ["CloudBillsTests"]

group = project.main_group
group_path.each do |part|
  group = group[part] || group.new_group(part)
end

# Check if file reference already exists in this group
existing = group.files.find { |f| f.path == filename }
if existing
  puts "File already in project: #{file_path}"
else
  file_ref = group.new_reference(filename)
  target.add_file_references([file_ref])
  project.save
  puts "Added #{file_path} to target '#{target_name}'"
end
