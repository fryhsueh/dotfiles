-- Prerequisites (Ubuntu / WSL2):
--   sudo apt update && sudo apt install -y build-essential unzip curl nodejs npm ripgrep fd-find
--   curl -LsSf https://astral.sh/uv/install.sh | sh
--   mkdir -p ~/.config && ln -sfn ~/.dotfiles/nvim ~/.config/nvim

-- 1. Set leader keys BEFORE loading lazy.nvim so plugin keymaps bind properly
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- 2. Bootstrap lazy.nvim (clones from GitHub automatically if missing)
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({
		"git",
		"clone",
		"--filter=blob:none",
		"--branch=stable",
		lazyrepo,
		lazypath,
	})
	if vim.v.shell_error ~= 0 then
		vim.api.nvim_echo({
			{ "Failed to clone lazy.nvim:\n", "ErrorMsg" },
			{ out, "WarningMsg" },
			{ "\nPress any key to exit..." },
		}, true, {})
		vim.fn.getchar()
		os.exit(1)
	end
end
vim.opt.rtp:prepend(lazypath)

-- Shared helpers & cleared augroup (prevents duplicate autocmds)
local user_augroup = vim.api.nvim_create_augroup("UserInitConfig", { clear = true })

local function has_c_compiler()
	return vim.fn.executable("gcc") == 1
		or vim.fn.executable("clang") == 1
		or vim.fn.executable("cc") == 1
end

-- Global Default
vim.opt.expandtab = true
vim.opt.shiftwidth = 2
vim.opt.tabstop = 2
vim.opt.softtabstop = 2

-- 4 spaces for Python, Rust, Java, C#, PHP, C/C++
vim.api.nvim_create_autocmd("FileType", {
	group = user_augroup,
	pattern = { "python", "rust", "java", "cs", "php", "c", "cpp" },
	callback = function()
		vim.opt_local.expandtab = true
		vim.opt_local.shiftwidth = 4
		vim.opt_local.tabstop = 4
		vim.opt_local.softtabstop = 4
	end,
})

-- Literal tabs for Go and Makefiles (required by gofmt and Make)
vim.api.nvim_create_autocmd("FileType", {
	group = user_augroup,
	pattern = { "go", "make" },
	callback = function()
		vim.opt_local.expandtab = false
		vim.opt_local.shiftwidth = 4
		vim.opt_local.tabstop = 4
		vim.opt_local.softtabstop = 4
	end,
})

-- 3. Initialize lazy.nvim and declare plugins
require("lazy").setup({
	spec = {
		{
			"folke/snacks.nvim",
			priority = 1000,
			lazy = false,
			opts = {
				notifier = { enabled = true, timeout = 5000 },
				picker = { enabled = true, focus = "list" },
				explorer = {
					enabled = true,
					replace_netrw = true,
				},
			},
			keys = {
				-- Files & Buffers
				{ "<leader>ff", function() Snacks.picker.files() end, desc = "Find Files" },
				{ "<leader>fs", function() Snacks.picker.smart() end, desc = "Smart Find (Recent + Open + Files)" },
				{ "<leader>fb", function() Snacks.picker.buffers() end, desc = "Switch Open Buffers" },
				{ "<leader>fr", function() Snacks.picker.recent() end, desc = "Recent Files" },
				{ "<leader>fe", function() Snacks.explorer() end, desc = "Toggle File Explorer" },
				{ "<leader>bd", function() Snacks.bufdelete() end, desc = "delete buffer" },
				{ "<leader>bo", function() Snacks.bufdelete.other() end, desc = "delete other buffers" },
				-- Text Search (Ripgrep)
        {
          "<leader>fg",
          function()
            Snacks.picker.pick({
              multi = { "grep", "grep_buffers" },
              live = true,
            })
          end,
          desc = "Grep Project + Open Buffers",
        },
				{ "<leader>fw", function() Snacks.picker.grep_word() end, desc = "Grep Word Under Cursor", mode = { "n", "x" } },

				-- Code / LSP Navigation
				{ "gr", function() Snacks.picker.lsp_references() end, nowait = true, desc = "LSP References" },
				{ "gI", function() Snacks.picker.lsp_implementations() end, desc = "LSP Implementations" },
				{ "<leader>ss", function() Snacks.picker.lsp_symbols() end, desc = "Document Symbols" },
				{ "<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, desc = "Workspace Symbols" },
				{ "<leader>sd", function() Snacks.picker.diagnostics() end, desc = "Project Diagnostics" },

				-- Utilities
				{ "<leader>fk", function() Snacks.picker.keymaps() end, desc = "Search Keymaps" },
				{ "<leader>f.", function() Snacks.picker.resume() end, desc = "Resume Last Picker" },
				{ "<leader>un", function() Snacks.notifier.show_history() end, desc = "Notification History" },
			},
		},
		{
			"nvim-treesitter/nvim-treesitter",
			branch = "master",
			build = ":TSUpdate",
			config = function()
				require("nvim-treesitter.configs").setup({
					ensure_installed = has_c_compiler() and { "lua", "python", "vim", "vimdoc", "query" } or {},
					highlight = { enable = true },
					indent = { enable = true },
				})
			end,
		},
		{
			"folke/tokyonight.nvim",
			lazy = false,
			priority = 1000,
			config = function()
				vim.cmd.colorscheme("tokyonight-night")
			end,
		},
		{
			"windwp/nvim-autopairs",
			event = "InsertEnter",
			config = function()
				require("nvim-autopairs").setup({
					check_ts = true,
				})
			end,
		},
		{
			"neovim/nvim-lspconfig",
			dependencies = {
				"williamboman/mason.nvim",
				"williamboman/mason-lspconfig.nvim",
			},
			config = function()
				require("mason").setup()
				local has_node_npm = vim.fn.executable("node") == 1 and vim.fn.executable("npm") == 1
				require("mason-lspconfig").setup({
					ensure_installed = has_node_npm and { "pyright" } or {},
				})

				vim.api.nvim_create_autocmd("LspAttach", {
					group = user_augroup,
					callback = function(event)
						local opts = { buffer = event.buf }
						vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
						vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
						vim.keymap.set("n", "<leader>e", vim.diagnostic.open_float, opts)
					end,
				})

				if vim.fn.has("nvim-0.11") == 1 then
					vim.lsp.enable("pyright")
				else
					require("lspconfig").pyright.setup({})
				end
			end,
		},
		{
			"folke/persistence.nvim",
			event = { "BufReadPre", "SessionLoadPost" },
			opts = {},
			keys = {
				{ "<leader>qs", function() require("persistence").load() end, desc = "Restore Current Dir Session" },
				{ "<leader>qS", function() require("persistence").select() end, desc = "Select Any Saved Session" },
				{ "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore Last Session" },
			},
		},
	},
	checker = { enabled = false },
})

-- 4. Self-diagnosing fresh-machine dependency checker
vim.api.nvim_create_autocmd("VimEnter", {
	group = user_augroup,
	callback = function()
		local missing_apt = {}
		local details = {}
		local commands = {}

		if not has_c_compiler() then
			table.insert(missing_apt, "build-essential")
			table.insert(details, "- gcc (required by nvim-treesitter to compile parsers)")
		end
		if vim.fn.executable("node") == 0 or vim.fn.executable("npm") == 0 then
			table.insert(missing_apt, "nodejs npm")
			table.insert(details, "- node/npm (required by Mason to install pyright)")
		end
		if vim.fn.executable("unzip") == 0 then
			table.insert(missing_apt, "unzip")
			table.insert(details, "- unzip (required by Mason to extract packages)")
		end
		if vim.fn.executable("rg") == 0 then
			table.insert(missing_apt, "ripgrep")
			table.insert(details, "- rg (required by snacks.picker for live grep)")
		end
		if vim.fn.executable("fd") == 0 and vim.fn.executable("fdfind") == 0 then
			table.insert(missing_apt, "fd-find")
			table.insert(details, "- fd/fdfind (recommended by snacks.picker for fast file search)")
		end

		if #missing_apt > 0 then
			table.insert(commands, "sudo apt update && sudo apt install -y " .. table.concat(missing_apt, " "))
		end

		if vim.fn.executable("uv") == 0 then
			table.insert(details, "- uv (recommended for Python virtualenvs and Dify)")
			table.insert(commands, "curl -LsSf https://astral.sh/uv/install.sh | sh")
		end

		if #details > 0 then
			local msg = table.concat({
				"Missing system tools:",
				table.concat(details, "\n"),
				"",
				"Run in terminal:",
				table.concat(commands, "\n"),
			}, "\n")

			vim.notify(msg, vim.log.levels.ERROR, {
				title = "System Dependency Check",
				timeout = 15000,
			})
		end
	end,
})

-- =========================================================================
-- 5. Personal settings, WSL2 clipboard, keymaps, and <leader>r Python runner
-- =========================================================================

-- Strip Windows carriage returns (\r / ^M) when pasting from Windows clipboard in WSL2
if vim.fn.has("wsl") == 1 then
	vim.g.clipboard = {
		name = "WslClipboard",
		copy = {
			["+"] = { "clip.exe" },
			["*"] = { "clip.exe" },
		},
		paste = {
			["+"] = {
				"powershell.exe",
				"-NoLogo",
				"-NoProfile",
				"-Command",
				"[Console]::Out.Write(((Get-Clipboard -Raw) -replace [char]13, ''))",
			},
			["*"] = {
				"powershell.exe",
				"-NoLogo",
				"-NoProfile",
				"-Command",
				"[Console]::Out.Write(((Get-Clipboard -Raw) -replace [char]13, ''))",
			},
		},
		cache_enabled = 0,
	}
end

vim.opt.number = true
vim.opt.clipboard = "unnamedplus"
vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.opt.foldlevel = 99
vim.opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp" }

-- Keymaps
vim.keymap.set("i", "jk", "<Esc>", { desc = "Exit Insert mode" })
vim.keymap.set("n", "<leader>p", '"+p', { desc = "Paste from system clipboard" })
vim.keymap.set("v", "<leader>p", '"+P', { desc = "Paste without overwriting clipboard" })
vim.keymap.set("n", "<leader>w", "<cmd>w<CR>", { desc = "Save file" })
vim.keymap.set("n", "<leader>z", "<cmd>e!<CR>", { desc = "Reload file from disk" })

-- Splits control
-- 1.Move
vim.keymap.set("n", "<C-h>", "<C-w>h", { desc = "Go to left split" })
vim.keymap.set("n", "<C-j>", "<C-w>j", { desc = "Go to lower split" })
vim.keymap.set("n", "<C-k>", "<C-w>k", { desc = "Go to upper split" })
vim.keymap.set("n", "<C-l>", "<C-w>l", { desc = "Go to right split" })

-- 2.Resize
vim.keymap.set("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase window height" })
vim.keymap.set("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease window height" })
vim.keymap.set("n", "<C-Left>", "<cmd>vertical resize -4<cr>", { desc = "Decrease window width" })
vim.keymap.set("n", "<C-Right>", "<cmd>vertical resize +4<cr>", { desc = "Increase window width" })

-- 3.New splits default positon
vim.opt.splitright = true -- vertical splits (<C-v>, :vsplit) open on the right
vim.opt.splitbelow = true -- horizontal splits (<C-s>, :split) open below

-- Toggle a persistent terminal from Normal or Terminal mode
vim.keymap.set({ "n", "t" }, "<C-/>", function()
  Snacks.terminal.toggle()
end, { desc = "Toggle Terminal" })

-- Python runner (<leader>r)
local run_buf = nil
vim.keymap.set("n", "<leader>r", function()
	local file = vim.fn.expand("%:p")
	if file == "" then
		vim.notify("Save the file first before running.", vim.log.levels.WARN)
		return
	end

	vim.cmd("update")
	if run_buf and vim.api.nvim_buf_is_valid(run_buf) then
		vim.api.nvim_buf_delete(run_buf, { force = true })
	end

	run_buf = vim.api.nvim_create_buf(false, true)
	vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = run_buf, silent = true })

	vim.cmd("botright 12split")
	vim.api.nvim_win_set_buf(0, run_buf)

	local file_dir = vim.fn.expand("%:p:h")
	local venv_py = vim.fs.find({ ".venv/bin/python3", "venv/bin/python3" }, {
		upward = true,
		path = file_dir,
	})[1]

	local cmd = { venv_py or "python3", file }
	if vim.fn.has("nvim-0.11") == 1 then
		vim.fn.jobstart(cmd, { term = true })
	else
		vim.fn.termopen(cmd)
	end
	vim.bo[run_buf].buflisted = false
end, { desc = "Run Python file in a fresh split" })

-- Auto-save persistence session on every file write (survives terminal force-close)
vim.api.nvim_create_autocmd("BufWritePost", {
	group = user_augroup,
	callback = function()
		if package.loaded["persistence"] then
			require("persistence").save()
		end
	end,
})
