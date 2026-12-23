# rsync_install

Installs or removes the rsync package.

## Actions

* `:install` - Installs the rsync package. Default action.
* `:create` - Alias for `:install`.
* `:upgrade` - Upgrades installed packages to the latest available versions.
* `:remove` - Removes the rsync package.
* `:delete` - Alias for `:remove`.

## Properties

* `package_name` - String or Array, default `'rsync'`. Package name or names to use.
* `package_version` - Version string or corresponding array of versions for `:install` and `:create`.

## Examples

### Install rsync

```ruby
rsync_install 'default'
```

### Remove rsync

```ruby
rsync_install 'default' do
  action :remove
end
```
