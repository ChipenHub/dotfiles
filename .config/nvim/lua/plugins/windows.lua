return {
    "smart-splits-nvim/smart-splits.nvim",
    version = "^3.0.0",
    -- Keep @pane-is-vim current for tmux's new-pane directory selection.
    lazy = false,
    dependencies = {
        {
            "smart-splits-nvim/backend-tmux",
            main = "smart-splits-backend-tmux",
            opts = {},
        },
        {
            "s1n7ax/nvim-window-picker",
            version = "2.*",
            opts = {
                hint = "floating-letter",
                show_prompt = false,
            },
        },
    },
    opts = {
        mux = { backend = vim.env.TMUX and "smart-splits-backend-tmux" or nil },
    },
    config = function(_, opts)
        vim.keymap.set("n", "<leader>m", require("config.windows").move_window, {
            desc = "Move window beside a chosen window",
        })
        require("smart-splits").setup(opts)
    end,
}
