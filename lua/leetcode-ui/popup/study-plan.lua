local Popup = require("leetcode-ui.popup")
local NuiTree = require("nui.tree")
local Line = require("leetcode-ui.line")
local config = require("leetcode.config")
local keys = config.user.keys
local log = require("leetcode.logger")
local t = require("leetcode.translator")
local utils = require("leetcode.utils")
local ui_utils = require("leetcode-ui.utils")
local question_picker = require("leetcode.picker.question")

---@class lc.ui.StudyPlanPopup : lc.ui.Popup
---@field detail lc.StudyPlan.Detail
---@field opts table<string, any>
---@field tree NuiTree
---@field _closed boolean
local StudyPlanPopup = Popup:extend("LeetStudyPlanPopup")

---@param q lc.cache.Question
---@return string, string
local function status_icon(q)
    local hl_entry = config.icons.hl.status[q.status]
    if hl_entry then
        return hl_entry[1], hl_entry[2]
    end
    return config.icons.status.todo, "leetcode_alt"
end

---@param detail lc.StudyPlan.Detail
---@return lc.ui.Line
local function build_top_title(detail)
    local title = Line()
    title:append(" " .. detail.name .. " ", "leetcode_header")
    local count_hl = detail.question_num > 0
            and detail.finished_num >= detail.question_num
            and "leetcode_easy"
        or "leetcode_ref"
    title:append(("(%d/%d)"):format(detail.finished_num, detail.question_num), count_hl)
    if detail.past_solved_num and detail.past_solved_num > 0 then
        title:append((" · %s %d"):format(t("Past Solved"), detail.past_solved_num), "leetcode_alt")
    end
    title:append(" ")
    return title
end

---@return lc.ui.Line
local function build_bottom_legend()
    local legend = Line()
    legend:append(" ")
    legend:append(config.icons.status.ac, "leetcode_easy")
    legend:append(" " .. t("Current Solved") .. "  ", "leetcode_alt")
    legend:append(config.icons.status.ac, "leetcode_alt")
    legend:append(" " .. t("Past Solved") .. "  ", "leetcode_alt")
    legend:append(config.icons.status.todo, "leetcode_alt")
    legend:append(" " .. t("Unsolved"), "leetcode_alt")
    legend:append(" │ ", "leetcode_indent")
    legend:append(
        ("<CR> %s  n %s  f %s  S %s  q %s "):format(
            t("Open/Toggle"),
            t("Next"),
            t("Search"),
            t("Sidebar"),
            t("Close")
        ),
        "leetcode_alt"
    )
    return legend
end

function StudyPlanPopup:close()
    if self._closed then
        return
    end
    self._closed = true
    if self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr) then
        vim.bo[self.bufnr].readonly = false
    end
    self:unmount()
end

function StudyPlanPopup:handle_leave()
    self:close()
end

---@param dir integer 1 for next, -1 for prev
function StudyPlanPopup:jump_group(dir)
    if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        return
    end
    local cur = vim.api.nvim_win_get_cursor(self.winid)[1]
    local total = vim.api.nvim_buf_line_count(self.bufnr)
    local lnum = cur + dir
    while lnum >= 1 and lnum <= total do
        local node = self.tree:get_node(lnum)
        if node and node.kind == "group" then
            vim.api.nvim_win_set_cursor(self.winid, { lnum, 0 })
            return
        end
        lnum = lnum + dir
    end
end

---@param expand boolean
function StudyPlanPopup:toggle_all(expand)
    for _, node in ipairs(self.tree:get_nodes()) do
        if node.kind == "group" then
            if expand then
                node:expand()
            else
                node:collapse()
            end
        end
    end
    self.tree:render()
end

function StudyPlanPopup:focus_first_unfinished()
    if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        return
    end
    local total = vim.api.nvim_buf_line_count(self.bufnr)
    for lnum = 1, total do
        local node = self.tree:get_node(lnum)
        if node and node.kind == "question" then
            local q = node.question
            if q.status ~= "ac" and (not q.paid_only or config.auth.is_premium) then
                vim.api.nvim_win_set_cursor(self.winid, { lnum, 0 })
                vim.api.nvim_win_call(self.winid, function()
                    vim.cmd("normal! zz")
                end)
                return
            end
        end
    end
end

function StudyPlanPopup:populate()
    local nodes = {}
    local group_nodes = {}

    for _, group in ipairs(self.detail.groups or {}) do
        local filtered = question_picker.filter(group.questions or {}, self.opts)
        if #filtered > 0 then
            local children = {}
            for _, q in ipairs(filtered) do
                table.insert(children, NuiTree.Node({ kind = "question", question = q }))
            end
            local gnode = NuiTree.Node({
                kind = "group",
                group = group,
            }, children)
            gnode:expand()
            table.insert(group_nodes, gnode)
        end
    end

    if #group_nodes == 0 then
        table.insert(nodes, NuiTree.Node({ kind = "empty" }))
    else
        for i, gnode in ipairs(group_nodes) do
            table.insert(nodes, gnode)
            if i < #group_nodes then
                table.insert(nodes, NuiTree.Node({ kind = "spacer" }))
            end
        end
    end

    local winid = self.winid

    self.tree = NuiTree({
        bufnr = self.bufnr,
        nodes = nodes,
        prepare_node = function(node)
            local line = Line()

            if node.kind == "spacer" then
                return line
            end

            if node.kind == "empty" then
                line:append(t("No matching questions"), "leetcode_alt")
                return line
            end

            if node.kind == "group" then
                local g = node.group
                local chevron = node:is_expanded() and " " or " "
                line:append(chevron, "leetcode_list")
                line:append(g.name, "leetcode_header")
                local count_hl = g.question_num > 0
                        and g.finished_num >= g.question_num
                        and "leetcode_easy"
                    or "leetcode_ref"
                line:append(("  %d/%d"):format(g.finished_num, g.question_num), count_hl)
                if g.past_solved_num > 0 and g.finished_num < g.question_num then
                    line:append(
                        (" · %s %d"):format(t("Past Solved"), g.past_solved_num),
                        "leetcode_alt"
                    )
                end
                return line
            end

            local q = node.question
            local icon, icon_hl = status_icon(q)
            line:append("  ")
            line:append(icon, icon_hl)
            line:append(" ")

            local fid = q.frontend_id .. "."
            local fid_pad = math.max(0, 5 - vim.api.nvim_strwidth(fid))
            line:append(fid .. (" "):rep(fid_pad), "leetcode_normal")
            line:append(" ")
            line:append(utils.translate(q.title, q.title_cn))

            if q.paid_only then
                local lock_icon = config.auth.is_premium and config.icons.unlock
                    or config.icons.lock
                line:append(" " .. lock_icon, "leetcode_medium")
            end

            local diff_text = t(q.difficulty)
            local content_width = (winid and vim.api.nvim_win_is_valid(winid))
                    and vim.api.nvim_win_get_width(winid)
                or 80
            local left_width = vim.api.nvim_strwidth(line:content())
            local diff_width = vim.api.nvim_strwidth(diff_text)
            local pad = math.max(2, content_width - left_width - diff_width)

            line:append((" "):rep(pad))
            line:append(diff_text, ui_utils.diff_to_hl(q.difficulty))

            return line
        end,
    })

    self.tree:render()
    self:focus_first_unfinished()

    local map_opts = { noremap = true, nowait = true }

    self:map("n", keys.confirm, function()
        local node = self.tree:get_node()
        if not node then
            return
        end

        if node.kind == "group" then
            if node:is_expanded() then
                node:collapse()
            else
                node:expand()
            end
            self.tree:render()
        elseif node.kind == "question" then
            local q = node.question
            self:close()
            vim.schedule(function()
                question_picker.select(q)
            end)
        end
    end, map_opts)

    self:map("n", keys.toggle, function()
        self:close()
    end, map_opts)

    self:map("n", "<Esc>", function()
        self:close()
    end, map_opts)

    self:map("n", "n", function()
        local candidates = question_picker.filter(self.detail.questions or {}, self.opts)
        for _, q in ipairs(candidates) do
            if q.status ~= "ac" and (not q.paid_only or config.auth.is_premium) then
                self:close()
                vim.schedule(function()
                    question_picker.select(q)
                end)
                return
            end
        end
        log.info(t("All questions in this study plan are completed"))
    end, map_opts)

    self:map("n", "f", function()
        local detail = self.detail
        local opts = vim.tbl_extend("force", {}, self.opts, {
            _title = ("%s (%d/%d)"):format(detail.name, detail.finished_num, detail.question_num),
        })
        self:close()
        vim.schedule(function()
            require("leetcode.picker").question(detail.questions, opts)
        end)
    end, map_opts)

    self:map("n", "S", function()
        local detail = self.detail
        self:close()
        vim.schedule(function()
            require("leetcode-ui.split.study-plan").get():open(detail, { focus = true })
        end)
    end, map_opts)

    self:map("n", "]]", function()
        self:jump_group(1)
    end, map_opts)

    self:map("n", "[[", function()
        self:jump_group(-1)
    end, map_opts)

    self:map("n", "zM", function()
        self:toggle_all(false)
    end, map_opts)

    self:map("n", "zR", function()
        self:toggle_all(true)
    end, map_opts)
end

function StudyPlanPopup:mount()
    StudyPlanPopup.super.mount(self)

    local winhighlight = "Normal:NormalSB,FloatBorder:FloatBorder"
    ui_utils.win_set_opts(self.winid, {
        winhighlight = winhighlight,
        wrap = false,
        cursorline = true,
    })
    ui_utils.win_set_opts(self.border.winid, {
        winhighlight = winhighlight,
    })

    self:populate()

    return self
end

---@param detail lc.StudyPlan.Detail
---@param opts? table<string, any>
function StudyPlanPopup:init(detail, opts)
    local width = math.min(96, math.max(60, math.floor(vim.o.columns * 0.8)))
    local height = math.min(40, math.max(16, math.floor(vim.o.lines * 0.78)))

    StudyPlanPopup.super.init(self, {
        position = "50%",
        size = {
            width = width,
            height = height,
        },
        enter = true,
        focusable = true,
        relative = "editor",
        border = {
            padding = {
                top = 1,
                bottom = 1,
                left = 2,
                right = 2,
            },
            style = "rounded",
            text = {
                top = build_top_title(detail),
                top_align = "center",
                bottom = build_bottom_legend(),
                bottom_align = "center",
            },
        },
        buf_options = {
            modifiable = false,
            readonly = false,
        },
    })

    self.detail = detail
    self.opts = opts or {}
    self._closed = false
end

---@type fun(detail: lc.StudyPlan.Detail, opts?: table<string, any>): lc.ui.StudyPlanPopup
local LeetStudyPlanPopup = StudyPlanPopup

return LeetStudyPlanPopup
