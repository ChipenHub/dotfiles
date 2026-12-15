-- Set up XDG directories via LAZY_STDPATH (set by wrapper script)
-- The lazy.nvim bootstrap will handle this

-- Load core config
require("config.options")
require("config.keymaps")
require("config.tmux")

-- Bootstrap lazy.nvim and load plugin specs
require("config.lazy-setup")

vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("lsp_completion", { clear = true }),
    callback = function(event)
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client:supports_method("textDocument/completion", event.buf) then
            vim.lsp.completion.enable(true, client.id, event.buf, { autotrigger = true })
            if vim.bo[event.buf].omnifunc == "v:lua.vim.lsp.omnifunc" then
                vim.api.nvim_buf_call(event.buf, function()
                    vim.opt_local.complete:prepend("o")
                end)
            end
        end
    end,
})

vim.lsp.config("basedpyright", {
    cmd = { "basedpyright-langserver", "--stdio" },
    filetypes = { "python" },
    root_markers = { "pyproject.toml", ".git" },
})

vim.lsp.config("clangd", {
    cmd = { "clangd", "--background-index" },
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
    root_markers = { { "compile_commands.json", "compile_flags.txt", ".clangd" }, ".git", "Makefile" },
})

vim.lsp.enable({ "basedpyright", "clangd" })
