-- Exercise the public command/keymap entry points with isolated editor state.
describe("command and keymap workflows", function()
	local original_vim, original_zoom, zoom, commands, mapping, events, layouts
	local window_count

	before_each(function()
		original_vim = _G.vim
		original_zoom = package.loaded["zoom"]
		commands, events, layouts = {}, {}, {}
		window_count = 2
		_G.vim = {
			fn = {
				winnr = function()
					return window_count
				end,
				winrestcmd = function()
					return "saved layout"
				end,
			},
			cmd = function(command)
				table.insert(layouts, command)
			end,
			api = {
				nvim_create_user_command = function(name, callback)
					commands[name] = callback
				end,
				nvim_create_augroup = function()
					return 1
				end,
				nvim_create_autocmd = function() end,
				nvim_tabpage_list_wins = function()
					return { 10, 11 }
				end,
				nvim_exec_autocmds = function(event, opts)
					table.insert(events, { event, opts.pattern, zoom.is_zoomed() })
				end,
			},
			keymap = {
				set = function(_, _, callback)
					mapping = callback
				end,
				del = function()
					mapping = nil
				end,
			},
			notify = function() end,
			log = { levels = { INFO = 1, WARN = 2 } },
		}
		package.loaded["zoom"] = nil
		zoom = require("zoom")
		zoom.setup({ key = "gz" })
	end)

	after_each(function()
		_G.vim = original_vim
		package.loaded["zoom"] = original_zoom
	end)

	it("toggles through the Ex command and reports each completed transition", function()
		commands.ZoomToggle()
		assert.is_true(zoom.is_zoomed())
		commands.ZoomToggle()
		assert.is_false(zoom.is_zoomed())
		assert.same({ "wincmd _", "wincmd |", "saved layout" }, layouts)
		assert.same({ { "User", "ZoomChanged", true }, { "User", "ZoomChanged", false } }, events)
	end)

	it("restores a keymap zoom through Ex and ignores repeated restore", function()
		mapping()
		commands.ZoomRestore()
		commands.ZoomRestore()
		assert.is_false(zoom.is_zoomed())
		assert.same({ "wincmd _", "wincmd |", "saved layout" }, layouts)
		assert.equals(2, #events)
	end)

	it("restores an Ex zoom through the configured keymap", function()
		commands.ZoomToggle()
		mapping()
		assert.is_false(zoom.is_zoomed())
		assert.equals("saved layout", layouts[#layouts])
		assert.equals(2, #events)
	end)

	it("does not emit state changes or layout commands for a single window", function()
		window_count = 1
		commands.ZoomToggle()
		mapping()
		commands.ZoomRestore()
		assert.is_false(zoom.is_zoomed())
		assert.same({}, layouts)
		assert.same({}, events)
	end)

	it("preserves an active layout across repeated setup and replacement commands", function()
		commands.ZoomToggle()
		zoom.setup({ key = "<leader>z" })
		assert.is_true(zoom.is_zoomed())
		commands.ZoomRestore()
		assert.is_false(zoom.is_zoomed())
		assert.same({ "wincmd _", "wincmd |", "saved layout" }, layouts)
		assert.equals(2, #events)
	end)
end)
