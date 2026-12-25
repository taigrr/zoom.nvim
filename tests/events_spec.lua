-- Observe public state inside User callbacks, as statusline integrations do.
describe('ZoomChanged lifecycle', function()
  local zoom, original_vim, previous_zoom, events, close_window, commands
  local windows, layout, failing_command

  before_each(function()
    original_vim = _G.vim
    previous_zoom = package.loaded.zoom
    package.loaded.zoom = nil
    events, commands = {}, {}
    windows = { 10, 11 }
    layout = '1resize 20|2resize 30|'
    failing_command = nil
    _G.vim = {
      fn = {
        winnr = function() return #windows end,
        winrestcmd = function() return layout end,
      },
      cmd = function(command)
        commands[#commands + 1] = command
        if command == failing_command then error('command failed') end
      end,
      api = {
        nvim_tabpage_list_wins = function() return windows end,
        nvim_create_user_command = function() end,
        nvim_create_augroup = function() return 1 end,
        nvim_create_autocmd = function(_, options) close_window = options.callback end,
        nvim_exec_autocmds = function(event, options)
          events[#events + 1] = {
            event = event, pattern = options.pattern,
            zoomed = zoom.is_zoomed(), status = zoom.status(),
            command_count = #commands,
          }
        end,
      },
      log = { levels = { INFO = 1, WARN = 2 } },
      notify = function() end,
    }
    zoom = require('zoom')
    zoom.setup()
  end)

  after_each(function()
    _G.vim = original_vim
    package.loaded.zoom = previous_zoom
  end)

  it('publishes committed state after maximize and restore commands', function()
    zoom.zoom()
    zoom.restore()
    assert.same({
      { event = 'User', pattern = 'ZoomChanged', zoomed = true,
        status = 'zoomed', command_count = 2 },
      { event = 'User', pattern = 'ZoomChanged', zoomed = false,
        status = 'not zoomed', command_count = 3 },
    }, events)
    assert.same({ 'wincmd _', 'wincmd |', layout }, commands)
  end)

  it('publishes window-close reset only once without restoring a stale layout', function()
    zoom.zoom()
    close_window({ match = '10' })
    close_window({ match = '11' })
    zoom.restore()
    assert.equals(2, #events)
    assert.is_false(events[2].zoomed)
    assert.equals('not zoomed', events[2].status)
    assert.equals(2, #commands)
  end)

  it('ignores malformed close IDs and windows created after zoom', function()
    zoom.zoom()
    for _, match in ipairs({ '', 'invalid', '12' }) do
      close_window({ match = match })
    end
    assert.is_true(zoom.is_zoomed())
    assert.equals(1, #events)
    close_window({ match = '11' })
    assert.is_false(zoom.is_zoomed())
    assert.equals(2, #events)
  end)

  it('replaces tracked windows and layout after a close reset', function()
    zoom.zoom()
    close_window({ match = '10' })
    windows = { 20, 21 }
    layout = '1resize 40|2resize 10|'
    zoom.zoom()
    close_window({ match = '11' })
    assert.is_true(zoom.is_zoomed())
    assert.equals(3, #events)
    zoom.restore()
    assert.equals(layout, commands[#commands])
    assert.equals(4, #events)
    assert.is_false(events[4].zoomed)
  end)

  it('does not publish state changes for no-ops or failed zoom attempts', function()
    zoom.restore()
    close_window({ match = '10' })
    windows = { 10 }
    zoom.zoom()
    windows = { 10, 11 }
    failing_command = 'wincmd |'
    zoom.zoom()
    close_window({ match = '10' })
    assert.same({}, events)
    assert.is_false(zoom.is_zoomed())
    failing_command = nil
    zoom.zoom()
    assert.equals(1, #events)
    assert.is_true(events[1].zoomed)
  end)
end)
