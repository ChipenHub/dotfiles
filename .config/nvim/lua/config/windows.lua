local M = {}

local function file_window(win)
    return vim.api.nvim_win_is_valid(win)
        and vim.api.nvim_win_get_config(win).relative == ""
        and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == ""
end

function M.move_window()
    local source = vim.api.nvim_get_current_win()
    if not file_window(source) then
        return
    end

    local target = require("window-picker").pick_window({
        filter_func = function(wins)
            return vim.tbl_filter(function(win)
                return win ~= source and file_window(win)
            end, wins)
        end,
    })
    if not target then
        return
    end

    -- A one-key prompt needs a command line even when cmdheight is normally 0.
    local cmdheight = vim.o.cmdheight
    vim.o.cmdheight = math.max(1, cmdheight)
    vim.api.nvim_echo({ { "Place window: h=left j=below k=above l=right (Esc cancels)" } }, false, {})
    local ok, key = pcall(vim.fn.getcharstr)
    vim.api.nvim_echo({ { "" } }, false, {})
    vim.o.cmdheight = cmdheight
    if not ok or not ({ h = true, j = true, k = true, l = true })[key] then
        return
    end
    if not file_window(source) or not file_window(target) then
        return
    end

    local result = vim.fn.win_splitmove(source, target, {
        vertical = key == "h" or key == "l",
        rightbelow = key == "j" or key == "l",
    })
    if result == 0 then
        vim.api.nvim_set_current_win(source)
    end
end

return M
