# frozen_string_literal: true

=begin

  login.rb

  aromancer login.

  by i2097i

=end

module Aromancer
  class Login

    KEY_FILE_NAME = :id_aromancer_login
    CRYPT_FILE_NAME = :crypt

    def self.run
      bytes = SecureRandom.rand(5555..11111)
      key_domain = "#{`whoami`.strip}@#{`cat /etc/hostname`.strip}.aromancer"
      Aromancer::Prompt.say("generating id_aromancer ssh key in #{self.key_path} using domain #{key_domain}")
      Aromancer::Prompt.say("ssh-keygen -t RSA -f #{self.key_path} -b #{bytes} -C #{key_domain}")
      keygen_result = `ssh-keygen -t RSA -f #{self.key_path} -b #{bytes} -C "#{key_domain}"`
      Aromancer::Prompt.say("ssh-keygen result: #{keygen_result}")
      unless File.exist?(self.key_path)
        Aromancer::Prompt.say("aromancer login ssh-keygen failed! unable to continue #{self.name}.#{__method__}")
        return false
      end
      system("chmod 700 #{self.key_path}")

      crypt_data = {}

      # load from existing data
      if File.exist?(Aromancer::Login.crypt_path)
        crypt_data = self.read_crypt!
      end

      write_state_callback = Proc.new{|incoming_data|
        # todo: encryption stuff
        Aromancer::Prompt.say("#{self.name} received #{incoming_data.to_s.length} ascii on callback stream")
        File.open(Aromancer::Login.crypt_path, "w") do |file|
          file.write(incoming_data.to_json)
        end
      }

      if File.exist?(Aromancer::Login.crypt_path)
        Aromancer::Memory::Legend.initialize_with_data(
          crypt_data,
          write_state_callback
        )
        Aromancer::Cli.run_serverless
      else
        raise "missing crypt_data!"
      end
    end

    def self.key_path
      @@key_path ||= File.join(
        self.ssh_dir,
        Aromancer::Login::KEY_FILE_NAME.to_s
      )
    end

    def self.crypt_path
      @@crypt_path ||= File.join(
        self.ssh_dir,
        Aromancer::Login::CRYPT_FILE_NAME.to_s
      )
    end

    private

    def self.read_crypt!
      raise "missing crypt!" unless File.exist?(Aromancer::Login.crypt_path)
      encrypted_data = File.read(Aromancer::Login.crypt_path)
      decoded_data = encrypted_data.dup
      JSON.parse(decrypted_data)
    end

    def self.ssh_dir
      File.join(
        ENV["HOME"],
        ".ssh"
      )
    end

  end
end
