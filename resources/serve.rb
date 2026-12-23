# frozen_string_literal: true

provides :rsync_serve
unified_mode true

# man rsyncd.conf for more info on each property
property :config_path, String, default: '/etc/rsyncd.conf'
property :globals, Hash, default: {}
property :service_name, String
property :config_group, String
property :config_mode, String, regex: /\A0[0-7]{3}\z/
property :path, String, required: [:create, :add]
property :comment, String
property :read_only, [true, false]
property :write_only, [true, false]
property :list, [true, false]
property :uid, [String, Integer]
property :gid, [String, Integer]
property :secrets_file, String
property :max_connections, Integer, default: 0
property :munge_symlinks, [true, false], default: true
property :use_chroot, [true, false]
property :numeric_ids, [true, false], default: true
property :fake_super, [true, false]
property :exclude_from, String
property :include_from, String
property :strict_modes, [true, false]
property :log_file, String
property :log_format, String
property :transfer_logging, [true, false]
# by default rsync sets no client timeout (lets client choose, but this is a trivial DOS) so we make a 10 minute one
property :timeout, Integer, default: 600, callbacks: { 'must be nonnegative' => proc { |n| n >= 0 } }
property :lock_file, String
property :prexfer_exec, String
property :postxfer_exec, String
property :incoming_chmod, String
property :outgoing_chmod, String

%i(auth_users hosts_allow hosts_deny include exclude dont_compress refuse_options).each do |option|
  property option, [String, Array], callbacks: {
    'must be a string or a nonempty list of single-line entries' => proc do |value|
      value.is_a?(String) || (!value.empty? && value.all? { |item| item.is_a?(String) && !item.strip.empty? && !item.match?(/[\r\n]/) })
    end,
  }
end

default_action :create

action :create do
  write_conf
end

action :add do
  write_conf
end

action :delete do
  write_conf
end

action :remove do
  write_conf
end

action_class do
  include Rsync::Cookbook::Helpers

  #
  # Walk collection for :add rsync_serve resources
  # Build and write the config template
  #
  def write_conf
    template(new_resource.config_path) do
      source   'rsyncd.conf.erb'
      cookbook 'rsync'
      owner    'root'
      group(config_setting(:config_group) || 'root')
      mode(config_setting(:config_mode) || '0640')
      variables(
        globals: global_modules,
        modules: rsync_modules
      )
      notifies :restart, "service[#{resolved_service_name}]", :delayed
    end

    service resolved_service_name do
      action :nothing
    end
  end

  # The list of attributes for this resource.
  #
  # @todo find a better way to do this
  #
  # @return [Array<String>]
  def resource_attributes
    %w(
      auth_users
      comment
      dont_compress
      exclude
      exclude_from
      fake_super
      gid
      hosts_allow
      hosts_deny
      include
      include_from
      incoming_chmod
      list
      lock_file
      log_file
      log_format
      max_connections
      munge_symlinks
      numeric_ids
      outgoing_chmod
      path
      postxfer_exec
      prexfer_exec
      read_only
      refuse_options
      secrets_file
      strict_modes
      timeout
      transfer_logging
      uid
      use_chroot
      write_only
    )
  end

  # The list of rsync server resources in the resource collection
  #
  # @return [Array<Chef::Resource>]
  def rsync_resources
    new_resource.run_context.resource_collection.select do |resource|
      resource.resource_name == :rsync_serve && resource.config_path == new_resource.config_path && create_action?(resource)
    end
  end

  # Perform replacement on specific (un)hyphenated config directives.
  #
  # @param [String] string
  #
  # @return [String]
  def unhyphenate(string)
    string.to_s.gsub(/(pre|post)xfer/, '\1-xfer')
  end

  # Expand "snake_case_things" to "snake case things".
  #
  # @param [String] string
  #
  # @return [String]
  def snake_to_space(string)
    string.to_s.tr('_', ' ')
  end

  # Converts a provider attribute to an rsync config directive.
  #
  # @param [String] string
  #
  # @return [String]
  def attribute_to_directive(string)
    unhyphenate(snake_to_space(string))
  end

  # The list of rsync modules defined in the resource collection.
  #
  # @return [Hash]
  def rsync_modules
    rsync_resources.each_with_object({}) do |resource, hash|
      hash[resource.name] ||= {}
      resource_attributes.each do |key|
        value = resource.send(key)
        next if value.nil?
        hash[resource.name][attribute_to_directive(key)] = value.is_a?(Array) ? value.join(' ') : value
      end
    end
  end

  # The global rsync configuration
  #
  # @return [Hash]
  def global_modules
    rsync_resources.each_with_object({}) do |resource, hash|
      resource.globals.each do |key, value|
        hash[attribute_to_directive(key)] = value unless value.nil?
      end
    end
  end

  def config_setting(key)
    values = rsync_resources.map { |resource| resource.public_send(key) }.compact.uniq
    raise ArgumentError, "Conflicting #{key} settings for #{new_resource.config_path}" if values.size > 1

    values.first
  end

  def create_action?(resource)
    Array(resource.action).any? { |action| %i(create add).include?(action) }
  end

  def resolved_service_name
    new_resource.service_name || rsync_service_name
  end
end
