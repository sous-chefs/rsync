# frozen_string_literal: true

require 'spec_helper'

describe 'rsync daemon settings' do
  platform 'ubuntu', '24.04'
  step_into :rsync_install, :rsync_serve, :rsync_service

  context 'with explicit package and unit settings' do
    recipe do
      rsync_install 'release' do
        package_version '3.2.7'
      end
      rsync_service 'custom' do
        binary_path '/opt/bin/rsync'
        restart_policy 'on-failure'
        limit_nofile 2048
      end
    end

    it { is_expected.to install_package('rsync').with(version: '3.2.7') }

    it 'writes the configured executable and daemon limits' do
      unit = chef_run.systemd_unit('rsync.service').content
      expect(unit).to include('ExecStart=/opt/bin/rsync --daemon', 'Restart=on-failure', 'LimitNOFILE=2048')
    end
  end

  context 'with independent lifecycle actions' do
    recipe do
      rsync_install 'upgrade' do
        action :upgrade
      end
      rsync_service 'nightly' do
        service_name 'mirror'
        action :disable
      end
      rsync_service 'daily' do
        action :enable
      end
    end

    it { is_expected.to upgrade_package('rsync') }
    it { is_expected.to enable_service('rsync') }
    it { is_expected.to disable_service('mirror') }
    it { is_expected.not_to stop_service('mirror') }
  end

  context 'with list options and custom ownership' do
    recipe do
      rsync_serve 'repo' do
        path '/data'
        config_group 'backup'
        config_mode '0600'
        uid 101
        gid 202
        hosts_allow %w(localhost 192.0.2.0/24)
        hosts_deny ['*']
        auth_users %w(bob alice:ro)
        exclude %w(*.bak *.tmp)
        include %w(*.txt *.md)
        refuse_options %w(delete remove-source-files)
        dont_compress %w(*.zip *.gz)
        timeout 0
      end
    end

    it 'formats each list and supports numeric identifiers and disabled timeouts' do
      file = '/etc/rsyncd.conf'
      is_expected.to create_template(file).with(group: 'backup', mode: '0600')
      ['uid = 101', 'gid = 202', 'hosts allow = localhost 192.0.2.0/24', 'hosts deny = *',
       'auth users = bob alice:ro', 'exclude = *.bak *.tmp', 'include = *.txt *.md',
       'refuse options = delete remove-source-files', 'dont compress = *.zip *.gz', 'timeout = 0'].each do |line|
        is_expected.to render_file(file).with_content(line)
      end
    end

    it 'rejects malformed limits and blank access lists' do
      resource = chef_run.find_resource(:rsync_serve, 'repo')
      { timeout: -1, config_mode: '8888', hosts_allow: [], auth_users: [''] }.each do |key, value|
        expect { resource.public_send(key, value) }.to raise_error(Chef::Exceptions::ValidationFailed)
      end
    end
  end

  context 'with conflicting permissions' do
    recipe do
      rsync_serve 'one' do
        path '/srv/one'
        config_mode '0644'
      end
      rsync_serve 'two' do
        path '/srv/two'
        config_mode '0600'
      end
    end

    it { expect { chef_run }.to raise_error(ArgumentError, /Conflicting config_mode/) }
  end

  context 'when removing a module' do
    recipe do
      rsync_serve 'main' do
        path '/srv'
        globals port: 888
      end
      rsync_serve 'old' do
        globals port: 123
        action :remove
      end
      rsync_serve 'inactive' do
        globals port: 555
        action :nothing
      end
    end

    it 'needs no retired path and ignores inactive global settings' do
      is_expected.to render_file('/etc/rsyncd.conf').with_content(/^port = 888$/)
      is_expected.not_to render_file('/etc/rsyncd.conf').with_content(/old|inactive/)
    end
  end
end
