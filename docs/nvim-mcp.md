# Neovim MCP with OpenCode and Copilot CLI

This configuration uses [nvim-mcp](https://github.com/linw1995/nvim-mcp) to let MCP clients inspect and interact with running Neovim instances. It supports tasks such as listing buffers, reading diagnostics, and using Neovim's LSP capabilities.

The integration has three parts:

1. The Neovim Lua plugin creates an RPC socket for each normal Neovim process.
2. The `nvim-mcp` Rust executable exposes those sockets through the Model Context Protocol.
3. OpenCode or GitHub Copilot CLI starts `nvim-mcp` and connects to the Neovim instances associated with the current project.

The Copilot instructions below apply to **GitHub Copilot CLI**. The `copilot.lua` completion plugin in this configuration is not an MCP client.

## Prerequisites

- Neovim with this configuration
- Git
- Cargo and the Rust toolchain
- OpenCode and/or GitHub Copilot CLI

Cargo installs `nvim-mcp` in Cargo's binary directory, normally `${HOME}/.cargo/bin`. Make sure that directory is on your `PATH`:

```bash
export PATH="${HOME}/.cargo/bin:${PATH}"
```

## Installation

The plugin is declared in `lua/plugins/nvim-mcp.lua` and registered in `init.lua`.

Install the plugin and build the Rust server with:

```vim
:Lazy install
```

For subsequent plugin updates, use:

```vim
:Lazy update nvim-mcp
```

The update also runs the plugin's Cargo build step, keeping the Lua plugin and Rust server synchronized.

Verify that the executable is available:

```bash
nvim-mcp --version
```

## Configure OpenCode

Register the MCP server in OpenCode's global configuration so it is available in every project:

```bash
opencode mcp add nvim --global -- nvim-mcp --connect auto
```

Check its status with:

```bash
opencode mcp list
```

OpenCode watches its configuration and should detect the new entry automatically. You can also use `/mcps` inside OpenCode to inspect MCP servers.

## Configure Copilot CLI

Register the same server in Copilot CLI's user-level configuration:

```bash
copilot mcp add nvim -- nvim-mcp --connect auto
```

This command manages `${HOME}/.copilot/mcp-config.json`. The equivalent configuration is:

```json
{
  "mcpServers": {
    "nvim": {
      "type": "local",
      "command": "nvim-mcp",
      "args": ["--connect", "auto"],
      "tools": ["*"]
    }
  }
}
```

Check the configuration with:

```bash
copilot mcp list
copilot mcp get nvim
```

## How to Use

Start Neovim before starting the MCP client so the project socket is available for discovery.

1. Open a project in Neovim:

   ```bash
   cd ~/src/my-project
   nvim .
   ```

2. In another terminal, start a client from the same Git worktree:

   ```bash
   cd ~/src/my-project
   opencode
   ```

   Or:

   ```bash
   cd ~/src/my-project
   copilot
   ```

3. Ask the assistant to use Neovim through the `nvim` MCP server. For example:

   - "Use the nvim MCP server to list my open Neovim buffers."
   - "Read the current Neovim diagnostics and summarize the errors."
   - "Use Neovim's LSP integration to inspect the symbol under the cursor."

Automatic discovery uses the current Git root, falling back to the working directory outside Git repositories. Starting the client and Neovim in the same Git worktree allows `--connect auto` to find the appropriate sockets. Each Neovim process has its own socket and connection ID, so multiple instances can be available at once.

The plugin deliberately skips sockets for temporary Git editor sessions involving `COMMIT_EDITMSG`, `MERGE_MSG`, `TAG_EDITMSG`, and `git-rebase-todo`.

## Verify the Neovim Socket

Inside Neovim, run:

```vim
:lua vim.print(vim.fn.serverlist())
```

The result should include a path resembling:

```text
/run/user/1000/nvim-mcp.<project-hash>.<pid>.sock
```

The exact location depends on the environment: the plugin prefers `XDG_RUNTIME_DIR`, then `TMPDIR`, and finally `/tmp`.

A separate `serverstart()` autocmd is not needed. The plugin creates sockets with the naming convention that `nvim-mcp --connect auto` expects.

## Troubleshooting

### `nvim-mcp` is not found

Confirm that Cargo's binary directory is on `PATH` and rebuild the plugin:

```vim
:Lazy build nvim-mcp
```

Then run:

```bash
command -v nvim-mcp
nvim-mcp --version
```

### No Neovim socket is listed

Check that the plugin is installed and loaded in `:Lazy`. Temporary Git commit and rebase editor sessions intentionally do not create MCP sockets.

For a normal Neovim session, you can initialize the plugin manually to help diagnose the problem:

```vim
:lua require('nvim-mcp').setup({})
```

Run `vim.fn.serverlist()` again afterward.

### The client cannot find the Neovim instance

- Start Neovim before starting OpenCode or Copilot CLI.
- Start both programs within the same Git worktree.
- Verify that the socket exists with `vim.fn.serverlist()`.
- Check the client configuration with `opencode mcp list` or `copilot mcp list`.

### LSP information or diagnostics are empty

Open the relevant file in Neovim and confirm that its language server is active. The MCP server exposes information available through Neovim; it does not start a separate language server itself.
