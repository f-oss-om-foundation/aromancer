# frozen_string_literal: true

#
# deserialization_testing.rb
#
# aromancer deserialization_testing.
#
# right now this is a simple example of utilizing the
#   Aromancer::Memory::Legend.instance.write_state_callback
#
# by i2097i
#

require "aromancer"

load_from_file_name = Aromancer::Storage.serverless_serialized_filepath

serialized_data = {}

# load from existing data
if File.exist?(load_from_file_name)
  serialized_data = JSON.parse File.read(load_from_file_name)
end

write_state_callback = Proc.new{|incoming_data|
  puts "received #{incoming_data.to_s.length} ascii on callback stream"
  File.open(load_from_file_name, "w") do |file|
    file.write(incoming_data.to_json)
  end
}

if File.exist?(load_from_file_name)

  # update override_path to change where aromancer serverless stores game data
  #
  # example:
  #
  # override_path = "/alternate/aromancer_home_directory"
  override_path = nil

  Aromancer::Memory::Legend.initialize_with_data(override_path, write_state_callback, serialized_data)
  Aromancer::Cli.run_serverless
else
  raise "missing serialized_data!"
end

