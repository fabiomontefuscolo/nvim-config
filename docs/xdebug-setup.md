# PHP Xdebug Setup for Neovim

This guide explains how to use Xdebug with Neovim for debugging PHP applications, including those running in Docker containers.

## Prerequisites

1. **vscode-php-debug** installed at `${HOME}/devel/vscode-php-debug/`
2. **nvim-dap** plugin (already configured in `lua/plugins/debug.lua`)
3. **Node.js** installed on your system
4. **Xdebug** installed in your PHP environment (or Docker container)

## Xdebug Configuration

### For Local PHP

Add the following to your `php.ini` file:

```ini
[xdebug]
zend_extension=xdebug.so
xdebug.mode=debug
xdebug.start_with_request=yes
xdebug.client_host=localhost
xdebug.client_port=9003
xdebug.idekey=VSCODE
```

### For Docker Containers

Add to your `php.ini` or `docker-php-ext-xdebug.ini`:

```ini
[xdebug]
zend_extension=xdebug.so
xdebug.mode=debug
xdebug.start_with_request=yes
xdebug.client_host=host.docker.internal  ; For Docker Desktop
# xdebug.client_host=172.17.0.1           ; Alternative for Linux
xdebug.client_port=9003
xdebug.idekey=VSCODE
xdebug.log=/tmp/xdebug.log               ; Optional: for troubleshooting
```

#### Docker Compose Example

```yaml
version: '3.8'
services:
  php:
    build: .
    volumes:
      - ./:/var/www/html
    ports:
      - "9003:9003"  # Expose Xdebug port
    environment:
      XDEBUG_MODE: debug
      XDEBUG_CONFIG: client_host=host.docker.internal
```

#### Docker Network Configuration

For Linux hosts, you may need to allow Docker to connect to your host:

```bash
# Find the Docker bridge IP
ip addr show docker0

# Allow connections from Docker network (adjust IP range as needed)
sudo ufw allow from 172.17.0.0/16 to any port 9003
```

## Path Mappings

The configuration includes path mappings for Docker containers. Adjust them in `lua/plugins/debug.lua`:

```lua
pathMappings = {
  ['/var/www/html'] = '${workspaceFolder}',  -- Maps container path to local
  ['/app'] = '${workspaceFolder}',           -- Alternative mapping
}
```

### How to Configure Path Mappings

1. **Container path**: The path inside your Docker container (e.g., `/var/www/html`)
2. **Local path**: Your local project directory (use `${workspaceFolder}` for current directory)

Example for custom setup:
```lua
pathMappings = {
  ['/var/www/myapp'] = vim.fn.getcwd() .. '/src',
}
```

## Usage

### Starting a Debug Session

1. Open your PHP file in Neovim
2. Set a breakpoint: Press `<leader>b` (default: `\b`)
3. Start debugging: Press `<F5>`
4. Select configuration:
   - **Listen for Xdebug**: Standard configuration (port 9003)
   - **Listen for Xdebug (Docker)**: With common Docker path mappings
   - **Listen for Xdebug (custom port)**: Prompts for custom port

### Debug Keybindings

- `<F5>` - Start/Continue debugging
- `<F1>` - Step Into
- `<F2>` - Step Over
- `<F3>` - Step Out
- `<F7>` - Toggle DAP UI
- `<leader>b` - Toggle breakpoint
- `<leader>B` - Set conditional breakpoint

### Triggering Xdebug

Once Neovim is listening for Xdebug:

#### Browser
Access your PHP application in a browser. Xdebug will automatically connect if `xdebug.start_with_request=yes`.

#### CLI
```bash
php -dxdebug.start_with_request=yes script.php
```

#### With Docker
```bash
docker exec -it your-container php -dxdebug.start_with_request=yes script.php
```

## Troubleshooting

### Xdebug Not Connecting

1. **Check if Xdebug is installed:**
   ```bash
   php -m | grep xdebug
   ```

2. **Verify port is accessible:**
   ```bash
   netstat -an | grep 9003
   ```

3. **Enable Xdebug logging:**
   Add to `php.ini`:
   ```ini
   xdebug.log=/tmp/xdebug.log
   xdebug.log_level=7
   ```

4. **Check Docker networking:**
   ```bash
   # From inside container
   ping host.docker.internal
   ```

### Path Mapping Issues

If breakpoints aren't working:

1. Check the paths in DAP UI console
2. Verify your `pathMappings` configuration
3. Use `:lua= require('dap').status()` to check current session

### Firewall Issues

```bash
# Allow Xdebug port
sudo ufw allow 9003/tcp
```

## Advanced Configuration

### Project-Specific Settings

Create `.nvim/dap-config.lua` in your project root:

```lua
local dap = require('dap')

dap.configurations.php = {
  {
    name = 'My Project Debug',
    type = 'php',
    request = 'launch',
    port = 9003,
    pathMappings = {
      ['/custom/container/path'] = vim.fn.getcwd(),
    },
  },
}
```

Then source it with `:luafile .nvim/dap-config.lua`

### Multiple Xdebug Instances

To debug multiple containers simultaneously, use different ports:

```lua
{
  name = 'Service 1',
  type = 'php',
  request = 'launch',
  port = 9003,
},
{
  name = 'Service 2',
  type = 'php',
  request = 'launch',
  port = 9004,
}
```

## Resources

- [Xdebug Documentation](https://xdebug.org/docs/)
- [nvim-dap Documentation](https://github.com/mfussenegger/nvim-dap)
- [vscode-php-debug](https://github.com/xdebug/vscode-php-debug)
