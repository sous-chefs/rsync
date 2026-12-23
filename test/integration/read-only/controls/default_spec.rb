# frozen_string_literal: true

control 'read-only' do
  # rsync is serving /tmp
  describe command('rsync rsync://127.0.0.1') do
    its('stdout') { should match /tmp/ }
    its('exit_status') { should eq 0 }
  end

  describe ini '/etc/rsyncd.conf' do
    its('tmp.read only') { should cmp 'true' }  # rsync is readonly
    its('tmp.uid') { should cmp 'nobody' }      # rsync is using nobody:nobody
    its('tmp.gid') { should cmp 'nobody' }      # rsync is using nobody:nobody
  end
end

control 'module-options' do
  describe file('/etc/rsyncd.conf') do
    its('mode') { should cmp '0600' }
    its('content') { should include 'exclude = *.bak *.tmp' }
    its('content') { should include 'refuse options = delete remove-source-files' }
    its('content') { should include 'hosts allow = 127.0.0.1 ::1' }
  end

  unit = os.family == 'debian' ? 'rsync' : 'rsyncd'
  describe command("systemctl show #{unit} -p Restart -p LimitNOFILE") do
    its('stdout') { should include 'Restart=on-failure' }
    its('stdout') { should include 'LimitNOFILE=2048' }
  end
end
