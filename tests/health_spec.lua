-- Exercise diagnostic output and early returns without Neovim installed.
describe("zoom.health diagnostics", function()
	local original_vim, original_zoom, original_health, original_loader
	local reports

	before_each(function()
		original_vim = _G.vim
		original_zoom = package.loaded["zoom"]
		original_health = package.loaded["zoom.health"]
		original_loader = package.preload["zoom"]
		reports = { ok = {}, error = {}, info = {} }
		_G.vim = {
			fn = { has = function() return 1 end },
			health = { start = function() end },
		}
		for level, messages in pairs(reports) do
			vim.health[level] = function(message, advice)
				table.insert(messages, { message, advice })
			end
		end
		vim.health.warn = function() error("unexpected setup warning") end
		package.loaded["zoom"] = {
			_setup_called = true,
			is_zoomed = function() return false end,
		}
		package.loaded["zoom.health"] = nil
	end)

	after_each(function()
		_G.vim = original_vim
		package.loaded["zoom"] = original_zoom
		package.loaded["zoom.health"] = original_health
		package.preload["zoom"] = original_loader
	end)

	it("reports unsupported Neovim with upgrade advice", function()
		vim.fn.has = function(feature)
			assert.equals("nvim-0.7", feature)
			return 0
		end
		require("zoom.health").check()
		assert.same({ { "Neovim >= 0.7 required", { "Update Neovim to 0.7 or later" } } }, reports.error)
	end)

	it("reports a load failure and stops before querying zoom state", function()
		package.loaded["zoom"] = nil
		package.preload["zoom"] = function() error("broken installation") end
		require("zoom.health").check()
		assert.same({ { "zoom module failed to load", { "Check plugin installation" } } }, reports.error)
		assert.same({ { "Neovim >= 0.7" } }, reports.ok)
		assert.same({}, reports.info)
	end)

	it("reports active zoom as information", function()
		package.loaded["zoom"].is_zoomed = function() return true end
		require("zoom.health").check()
		assert.same({ { "Currently zoomed" } }, reports.info)
		assert.same({}, reports.error)
		assert.same({ { "Neovim >= 0.7" }, { "zoom module loaded" },
			{ "require('zoom').setup() has been called" } }, reports.ok)
	end)

	it("reports an unzoomed layout as healthy", function()
		require("zoom.health").check()
		assert.same({}, reports.info)
		assert.same({}, reports.error)
		assert.same({ "Not currently zoomed" }, reports.ok[#reports.ok])
	end)

	it("returns without checking the plugin when the health API is unavailable", function()
		vim.health = {}
		vim.fn.has = function() error("version check should not run") end
		require("zoom.health").check()
		assert.same({ ok = {}, error = {}, info = {} }, reports)
	end)
end)
