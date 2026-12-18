local models = {
  copilot = 'claude-sonnet-5-5',
  kimi = 'kimi-k3',
  deepseek = 'deepseek-v4-pro',
}
local adapter = models[os.getenv 'CODECOMPANION_ADAPTER' or ''] and os.getenv 'CODECOMPANION_ADAPTER' or 'copilot'
local default = { adapter = adapter, model = models[adapter] }

return {
  'olimorris/codecompanion.nvim',
  version = '^20.0.0',
  dependencies = {
    'nvim-lua/plenary.nvim',
    'nvim-treesitter/nvim-treesitter',
    'ravitemer/mcphub.nvim',
  },
  opts = {
    extensions = {
      mcphub = {
        callback = "mcphub.extensions.codecompanion",
        opts = {
          make_vars = true,
          make_slash_commands = true,
          show_result_in_chat = true
        }
      }
    },
    interactions = {
      chat = {
        tools = {
          opts = {
            auto_submit_errors = true,
            auto_submit_success = true,
            default_tools = {
              'cmd_runner',
              'create_file',
              'delete_file',
              'fetch_webpage',
              'files',
              'file_search',
              'full_stack_dev',
              'get_changed_files',
              'grep_search',
              'insert_edit_into_file',
              'list_code_usages',
              'mcp',
              'memory',
              'next_edit_suggestion',
              'read_file',
              'web_search',
            }
          },
        },
        adapter = default,
      },
      inline = { adapter = default },
      cmd = { adapter = default },
    },
    -- note: the log_level is in `opts.opts`
    opts = {
      log_level = 'debug',
    },
    display = {
      diff = {
        provider_opts = {
          inline = {
            layout = 'buffer',   -- float|buffer - Where to display the diff
            opts = {
              context_lines = 3, -- Number of context lines in hunks
            },
          },
        },
      },
    },
  },
  keys = {
    {
      '<leader>aa',
      '<cmd>CodeCompanionActions<cr>',
      mode = { 'n', 'v' },
      desc = 'CodeCompanion Actions',
    },
    {
      '<leader>at',
      '<cmd>CodeCompanionChat Toggle<cr>',
      mode = { 'n', 'v' },
      desc = 'Toggle CodeCompanion Chat',
    },
    {
      '<leader>ac',
      '<cmd>CodeCompanionChat<cr>',
      mode = { 'n', 'v' },
      desc = 'Open CodeCompanion Chat',
    },
    {
      'ga',
      '<cmd>CodeCompanionChat Add<cr>',
      mode = 'v',
      desc = 'Add selection to CodeCompanion',
    }, -- Note: Overrides built-in 'ga' (print ASCII)
  },
}
