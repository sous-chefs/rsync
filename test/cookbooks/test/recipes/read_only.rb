# frozen_string_literal: true

apt_update 'update' if platform_family?('debian')

rsync_install 'default'

rsync_service 'default' do
  restart_policy 'on-failure'
  limit_nofile 2048
end

rsync_serve 'tmp' do
  path '/tmp'
  uid 'nobody'
  gid 'nobody'
  read_only true
  exclude %w(*.bak *.tmp)
  refuse_options %w(delete remove-source-files)
  hosts_allow %w(127.0.0.1 ::1)
  config_mode '0600'
end
