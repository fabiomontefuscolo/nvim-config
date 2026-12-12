local opts = {
  enabled = true, -- Master switch: false disables keymaps/commands completely
  lang = 'nl', -- Active language at startup (a key from the voices table)
  voices = { -- Voice per language: name in data_dir/voices, or path to .onnx
    nl = 'nl_NL-mls-medium',
    en = 'en_US-lessac-medium',
  },
  speed = 1.0, -- Speech rate: 1.0 = normal, 1.2 = faster, 0.8 = slower
  data_dir = vim.fn.stdpath 'data' .. '/tts', -- Piper venv + downloaded voices
}

local jobs = {} ---@type vim.SystemObj[]
local playing = false
local session_enabled = true
local current_lang = opts.lang

local function is_playing()
  return playing
end

local function stop()
  playing = false
  local current = jobs
  jobs = {}
  for _, job in ipairs(current) do
    if not job:is_closing() then
      job:kill(9)
    end
  end
end

local function model_path()
  local voice = opts.voices[current_lang]
  if voice:match '%.onnx$' then
    return voice
  end
  return opts.data_dir .. '/voices/' .. voice .. '.onnx'
end

---@param lang? string Cycles through the configured languages when omitted
local function set_lang(lang)
  if not lang or lang == '' then
    local langs = vim.tbl_keys(opts.voices)
    table.sort(langs)
    lang = langs[1]
    for i, name in ipairs(langs) do
      if name == current_lang then
        lang = langs[i % #langs + 1]
        break
      end
    end
  end

  if not opts.voices[lang] then
    vim.notify('Unknown TTS language: ' .. lang, vim.log.levels.ERROR)
    return
  end

  stop()
  current_lang = lang
  vim.notify('TTS language: ' .. lang .. ' (' .. opts.voices[lang] .. ')')
end

---@param model string
local function sample_rate(model)
  local file = io.open(model .. '.json', 'r')
  if not file then
    return 22050
  end
  local ok, config = pcall(vim.json.decode, file:read '*a')
  file:close()
  return (ok and config.audio and config.audio.sample_rate) or 22050
end

---@param bufnr integer
---@param cmd_opts? vim.api.keyset.create_user_command.command_args
local function get_text(bufnr, cmd_opts)
  -- Command range (e.g. :'<,'>Tts or :10,20Tts)
  if cmd_opts and cmd_opts.range and cmd_opts.range > 0 then
    local lines = vim.api.nvim_buf_get_lines(
      bufnr,
      cmd_opts.line1 - 1,
      cmd_opts.line2,
      false
    )
    return table.concat(lines, '\n')
  end

  -- Active visual selection
  local mode = vim.api.nvim_get_mode().mode
  if mode == 'v' or mode == 'V' or mode == '\22' then
    local start_pos = vim.fn.getpos 'v'
    local end_pos = vim.fn.getpos '.'
    local lines = vim.fn.getregion(start_pos, end_pos, { type = mode })
    -- Leave visual mode so the selection doesn't stay active while listening
    vim.cmd 'normal! \27'
    return table.concat(lines, '\n')
  end

  -- Whole buffer
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
  return table.concat(lines, '\n')
end

---@param message string
---@param code integer
---@param signal? integer
---@param stderr? string
local function report_error(message, code, signal, stderr)
  if code ~= 0 and (signal or 0) == 0 then
    vim.schedule(function()
      vim.notify(message .. vim.trim(stderr or ''), vim.log.levels.ERROR)
    end)
  end
end

---@param cmd_opts? vim.api.keyset.create_user_command.command_args
local function toggle(cmd_opts)
  if is_playing() then
    stop()
    return
  end

  if not session_enabled then
    vim.notify('TTS is disabled (:TtsEnable to re-enable)', vim.log.levels.WARN)
    return
  end

  local piper = opts.data_dir .. '/venv/bin/piper'
  if vim.fn.executable(piper) ~= 1 then
    vim.notify('Piper not found: ' .. piper, vim.log.levels.ERROR)
    return
  end
  if vim.fn.executable 'paplay' ~= 1 then
    vim.notify('paplay is not installed or not in PATH', vim.log.levels.ERROR)
    return
  end

  local model = model_path()
  if vim.fn.filereadable(model) ~= 1 then
    vim.notify('Piper voice not found: ' .. model, vim.log.levels.ERROR)
    return
  end

  local text = get_text(vim.api.nvim_get_current_buf(), cmd_opts)
  if text:match '^%s*$' then
    vim.notify('Nothing to read', vim.log.levels.INFO)
    return
  end

  playing = true

  -- Play raw PCM streamed by Piper as it is synthesized
  local player
  player = vim.system({
    'paplay',
    '--raw',
    '--format=s16le',
    '--rate=' .. sample_rate(model),
    '--channels=1',
  }, { stdin = true }, function(res)
    vim.schedule(function()
      -- Only stop if this player still owns the active session, so a
      -- previous playback ending can't kill a newly started one
      if jobs[1] == player then
        stop()
      end
    end)
    report_error('TTS playback error: ', res.code, res.signal, res.stderr)
  end)

  local synth = vim.system({
    piper,
    '--model',
    model,
    '--length-scale',
    tostring(1 / opts.speed),
    '--output-raw',
  }, {
    stdin = text,
    stdout = function(_, data)
      if data and playing then
        pcall(player.write, player, data)
      end
    end,
  }, function(res)
    pcall(player.write, player, nil) -- Close stdin so paplay can finish
    report_error('TTS synthesis error: ', res.code, res.signal, res.stderr)
  end)

  jobs = { player, synth }
end

return {
  name = 'tts',
  dir = vim.fn.stdpath 'config',
  virtual = true,
  enabled = opts.enabled,
  opts = opts,
  cmd = { 'Tts', 'TtsStop', 'TtsEnable', 'TtsDisable', 'TtsLang' },
  keys = {
    {
      '<leader>v',
      function()
        toggle()
      end,
      mode = { 'n', 'v' },
      desc = '[V]oice: Read file/selection aloud (toggle)',
    },
    {
      '<leader>vl',
      function()
        set_lang()
      end,
      desc = '[V]oice: Switch [L]anguage',
    },
  },
  config = function()
    vim.api.nvim_create_user_command('Tts', toggle, {
      range = true,
      desc = 'Read file/selection aloud (toggle)',
    })
    vim.api.nvim_create_user_command('TtsStop', stop, {
      desc = 'Stop text-to-speech playback',
    })
    vim.api.nvim_create_user_command('TtsLang', function(cmd_opts)
      set_lang(cmd_opts.args)
    end, {
      nargs = '?',
      complete = function()
        local langs = vim.tbl_keys(opts.voices)
        table.sort(langs)
        return langs
      end,
      desc = 'Set TTS language (no argument cycles through them)',
    })
    vim.api.nvim_create_user_command('TtsEnable', function()
      session_enabled = true
      vim.notify 'TTS enabled'
    end, { desc = 'Enable text-to-speech for this session' })
    vim.api.nvim_create_user_command('TtsDisable', function()
      session_enabled = false
      stop()
      vim.notify 'TTS disabled'
    end, { desc = 'Disable text-to-speech for this session' })

    vim.api.nvim_create_autocmd('VimLeavePre', {
      group = vim.api.nvim_create_augroup('tts-cleanup', { clear = true }),
      callback = stop,
    })
  end,
}
