local Split = require("leetcode-ui.split")
local NuiTree = require("nui.tree")
local Line = require("leetcode-ui.line")
local config = require("leetcode.config")
local log = require("leetcode.logger")
local t = require("leetcode.translator")
local utils = require("leetcode.utils")
local ui_utils = require("leetcode-ui.utils")

---@class lc.ui.StudyPlanSidebar : lc-ui.Split
---@field detail lc.StudyPlan.Detail|nil
---@field tree NuiTree|nil
---@field active boolean
---@field collapsed table<string, boolean>
---@field _autocmds_registered boolean
local StudyPlanSidebar = Split:extend("LeetStudyPlanSidebar")

local augroup = vim.api.nvim_create_augroup("leetcode_study_plan_sidebar", { clear = true })

---@param str string
---@param max_width integer
---@return string
local function truncate_str(str, max_width)
    if max_width <= 0 then
        return ""
    end
    if vim.api.nvim_strwidth(str) <= max_width then
        return str
    end
    if max_width == 1 then
        return "…"
    end

    local target = max_width - 1
    local chars = vim.fn.strchars(str)
    local out = {}
    local width = 0

    for i = 0, chars - 1 do
        local ch = vim.fn.strcharpart(str, i, 1)
        local cw = vim.api.nvim_strwidth(ch)
        if width + cw > target then
            break
        end
        width = width + cw
        out[#out + 1] = ch
    end

    return table.concat(out) .. "…"
end

---@param q lc.cache.Question
---@return string, string
local function status_icon(q)
    local hl_entry = config.icons.hl.status[q.status]
    if hl_entry then
        return hl_entry[1], hl_entry[2]
    end
    return config.icons.status.todo, "leetcode_alt"
end

---@return string|nil
local function current_question_slug()
    local tabp = vim.api.nvim_get_current_tabpage()
    for _, tab in ipairs(utils.question_tabs()) do
        if tab.tabpage == tabp and tab.question and tab.question.q then
            return tab.question.q.title_slug
        end
    end
    return nil
end

---@return integer
function StudyPlanSidebar:_content_width()
    if self.winid and vim.api.nvim_win_is_valid(self.winid) then
        return math.max(16, vim.api.nvim_win_get_width(self.winid))
    end
    local cfg_w = config.user.study_plan and config.user.study_plan.sidebar.width
    if type(cfg_w) == "number" then
        return math.max(16, cfg_w)
    end
    return 36
end

function StudyPlanSidebar:_apply_buf_opts()
    if not (self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr)) then
        return
    end
    ui_utils.buf_set_opts(self.bufnr, {
        modifiable = false,
        readonly = false,
        buflisted = false,
        swapfile = false,
        buftype = "nofile",
        filetype = "leetcode_study_plan_sidebar",
    })
end

function StudyPlanSidebar:_apply_win_opts()
    if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        return
    end
    ui_utils.win_set_opts(self.winid, {
        winhighlight = "Normal:NormalSB,FloatBorder:FloatBorder",
        wrap = false,
        cursorline = true,
        cursorcolumn = false,
        number = false,
        relativenumber = false,
        signcolumn = "no",
        foldcolumn = "0",
        list = false,
        spell = false,
        colorcolumn = "",
        winfixwidth = true,
    })
    ui_utils.win_set_winfixbuf(self.winid)
end

function StudyPlanSidebar:_setup_keymaps()
    local keys = config.user.keys
    local map_opts = { noremap = true, nowait = true }

    local function node_at_cursor()
        if not self.tree then
            return nil
        end
        local winid = vim.api.nvim_get_current_win()
        if vim.api.nvim_win_get_buf(winid) ~= self.bufnr then
            winid = self.winid
        end
        if not (winid and vim.api.nvim_win_is_valid(winid)) then
            return nil
        end
        local lnum = vim.api.nvim_win_get_cursor(winid)[1]
        return self.tree:get_node(lnum)
    end

    local function toggle_or_open()
        local node = node_at_cursor()
        if not node then
            return
        end

        if node.kind == "group" then
            if node:is_expanded() then
                node:collapse()
                self.collapsed[node.group.slug] = true
            else
                node:expand()
                self.collapsed[node.group.slug] = false
            end
            self.tree:render()
        elseif node.kind == "question" then
            self:jump_to_question(node.question)
        end
    end

    self:map("n", keys.confirm, toggle_or_open, map_opts)

    self:map("n", { "o", "za" }, function()
        local node = node_at_cursor()
        if not node then
            return
        end
        if node.kind == "group" then
            if node:is_expanded() then
                node:collapse()
                self.collapsed[node.group.slug] = true
            else
                node:expand()
                self.collapsed[node.group.slug] = false
            end
            self.tree:render()
        elseif node.kind == "question" then
            local parent_id = node:get_parent_id()
            local parent = parent_id and self.tree:get_node(parent_id)
            if parent and parent.kind == "group" then
                parent:collapse()
                self.collapsed[parent.group.slug] = true
                self.tree:render()
                self:_focus_group(parent.group.slug)
            end
        end
    end, map_opts)

    self:map("n", keys.toggle, function()
        self:close()
    end, map_opts)

    self:map("n", "n", function()
        self:jump_next_unfinished()
    end, map_opts)

    self:map("n", "c", function()
        self:focus_current_or_unfinished(true)
    end, map_opts)

    self:map("n", "f", function()
        if not self.detail then
            return
        end
        local detail = self.detail
        require("leetcode.picker").question(detail.questions, {
            _title = ("%s (%d/%d)"):format(detail.name, detail.finished_num, detail.question_num),
        })
    end, map_opts)

    self:map("n", "r", function()
        self:refresh(false)
    end, map_opts)

    self:map("n", "s", function()
        self:switch_plan()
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

function StudyPlanSidebar:_setup_autocmds()
    if self._autocmds_registered then
        return
    end
    self._autocmds_registered = true

    vim.api.nvim_create_autocmd("TabLeave", {
        group = augroup,
        callback = function()
            if self.active then
                self:_hide_window()
            end
        end,
    })

    vim.api.nvim_create_autocmd("TabEnter", {
        group = augroup,
        callback = function()
            if not (self.active and self.detail) then
                return
            end
            vim.schedule(function()
                if not (self.active and self.detail) then
                    return
                end
                local prev_win = vim.api.nvim_get_current_win()
                if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
                    self:_show_window(false)
                end
                self:render_tree()
                self:focus_current_or_unfinished(false)
                if prev_win and vim.api.nvim_win_is_valid(prev_win) and prev_win ~= self.winid then
                    pcall(vim.api.nvim_set_current_win, prev_win)
                end
            end)
        end,
    })

    vim.api.nvim_create_autocmd("WinClosed", {
        group = augroup,
        callback = function()
            if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
                return
            end
            vim.schedule(function()
                if not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
                    return
                end
                local tabp = vim.api.nvim_win_get_tabpage(self.winid)
                local wins = vim.api.nvim_tabpage_list_wins(tabp)
                if #wins == 1 and wins[1] == self.winid then
                    if #vim.api.nvim_list_tabpages() > 1 then
                        self:_hide_window()
                    end
                end
            end)
        end,
    })

    vim.api.nvim_create_autocmd("WinResized", {
        group = augroup,
        callback = function()
            if
                self.tree
                and self.winid
                and vim.api.nvim_win_is_valid(self.winid)
                and vim.tbl_contains(vim.v.event.windows or {}, self.winid)
            then
                self.tree:render()
            end
        end,
    })
end

function StudyPlanSidebar:_hide_window()
    if self.winid and vim.api.nvim_win_is_valid(self.winid) then
        pcall(Split.hide, self)
    end
    self.visible = false
end

---@param focus? boolean
function StudyPlanSidebar:_show_window(focus)
    local prev_win = vim.api.nvim_get_current_win()
    local buf_valid = self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr)

    if not self._.mounted or not buf_valid then
        self._.mounted = false
        self.visible = false
        Split.mount(self)
        self:_apply_buf_opts()
        self:_setup_keymaps()
    elseif not (self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        self.visible = false
        Split.show(self)
        self:_apply_buf_opts()
        self:_setup_keymaps()
    end

    self.visible = true
    self:_apply_win_opts()

    if focus and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        pcall(vim.api.nvim_set_current_win, self.winid)
    elseif not focus and prev_win and vim.api.nvim_win_is_valid(prev_win) then
        pcall(vim.api.nvim_set_current_win, prev_win)
    end
end

function StudyPlanSidebar:render_tree()
    if not (self.detail and self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr)) then
        return
    end

    local detail = self.detail
    local cur_slug = current_question_slug()

    local nodes = {
        NuiTree.Node({ kind = "header_title" }),
        NuiTree.Node({ kind = "header_progress" }),
    }

    if detail.past_solved_num and detail.past_solved_num > 0 then
        table.insert(nodes, NuiTree.Node({ kind = "header_past" }))
    end

    table.insert(nodes, NuiTree.Node({ kind = "divider" }))

    local group_nodes = {}
    for _, group in ipairs(detail.groups or {}) do
        local children = {}
        local contains_current = false
        for _, q in ipairs(group.questions or {}) do
            if cur_slug and q.title_slug == cur_slug then
                contains_current = true
            end
            table.insert(children, NuiTree.Node({ kind = "question", question = q }))
        end

        local gnode = NuiTree.Node({
            kind = "group",
            group = group,
        }, children)

        if contains_current then
            self.collapsed[group.slug] = false
        end
        if not self.collapsed[group.slug] then
            gnode:expand()
        end

        table.insert(group_nodes, gnode)
    end

    if #group_nodes == 0 then
        table.insert(nodes, NuiTree.Node({ kind = "empty" }))
    else
        for _, gnode in ipairs(group_nodes) do
            table.insert(nodes, gnode)
        end
    end

    table.insert(nodes, NuiTree.Node({ kind = "divider" }))
    table.insert(nodes, NuiTree.Node({ kind = "footer_1" }))
    table.insert(nodes, NuiTree.Node({ kind = "footer_2" }))

    ui_utils.buf_set_opts(self.bufnr, { modifiable = true, readonly = false })
    vim.api.nvim_buf_clear_namespace(self.bufnr, -1, 0, -1)
    vim.api.nvim_buf_set_lines(self.bufnr, 0, -1, false, {})

    self.tree = NuiTree({
        bufnr = self.bufnr,
        ns_id = self.ns_id,
        nodes = nodes,
        prepare_node = function(node)
            local line = Line()
            local width = self:_content_width()

            if node.kind == "divider" then
                line:append(" " .. ("─"):rep(math.max(1, width - 2)), "leetcode_indent")
                return line
            end

            if node.kind == "header_title" then
                line:append(" 󰠠 ", "leetcode_info")
                line:append(truncate_str(detail.name, width - 4), "leetcode_header")
                return line
            end

            if node.kind == "header_progress" then
                local total = detail.question_num or 0
                local done = detail.finished_num or 0
                local pct = total > 0 and math.floor(done * 100 / total + 0.5) or 0
                local stats = (" %d%% (%d/%d)"):format(pct, done, total)
                local stats_w = vim.api.nvim_strwidth(stats)
                local bar_w = math.max(6, width - 2 - stats_w)
                local filled = total > 0 and math.min(bar_w, math.floor(done * bar_w / total + 0.5))
                    or 0
                local empty = math.max(0, bar_w - filled)

                line:append(" ")
                if filled > 0 then
                    line:append(("█"):rep(filled), "leetcode_easy")
                end
                if empty > 0 then
                    line:append(("░"):rep(empty), "leetcode_alt")
                end
                local stats_hl = total > 0 and done >= total and "leetcode_easy" or "leetcode_ref"
                line:append(stats, stats_hl)
                return line
            end

            if node.kind == "header_past" then
                line:append(" ")
                line:append(config.icons.status.ac, "leetcode_alt")
                line:append(
                    (" %s %d"):format(t("Past Solved"), detail.past_solved_num),
                    "leetcode_alt"
                )
                return line
            end

            if node.kind == "empty" then
                line:append(" " .. t("No matching questions"), "leetcode_alt")
                return line
            end

            if node.kind == "footer_1" then
                local text = ("<CR> %s  n %s  c %s"):format(t("Open"), t("Next"), t("Locate"))
                line:append(" " .. truncate_str(text, width - 2), "leetcode_alt")
                return line
            end

            if node.kind == "footer_2" then
                local text = ("f %s  r %s  s %s  q %s"):format(
                    t("Search"),
                    t("Refresh"),
                    t("Switch"),
                    t("Close")
                )
                line:append(" " .. truncate_str(text, width - 2), "leetcode_alt")
                return line
            end

            if node.kind == "group" then
                local g = node.group
                local chevron = node:is_expanded() and " " or " "
                local count_str = (" %d/%d"):format(g.finished_num, g.question_num)
                local count_w = vim.api.nvim_strwidth(count_str)
                local avail_name_w = math.max(4, width - 1 - 2 - count_w - 1)
                local name_str = truncate_str(g.name, avail_name_w)
                local pad = math.max(1, width - 1 - 2 - vim.api.nvim_strwidth(name_str) - count_w)

                line:append(" ")
                line:append(chevron, "leetcode_list")
                line:append(name_str, "leetcode_header")
                line:append((" "):rep(pad))

                local count_hl = g.question_num > 0
                        and g.finished_num >= g.question_num
                        and "leetcode_easy"
                    or "leetcode_ref"
                line:append(count_str, count_hl)
                return line
            end

            -- node.kind == "question"
            local q = node.question
            local is_current = current_question_slug() == q.title_slug
            local icon, icon_hl = status_icon(q)
            local diff_hl = ui_utils.diff_to_hl(q.difficulty)

            if is_current then
                line:append("▸ ", "leetcode_info")
            else
                line:append("  ")
            end

            line:append(icon, icon_hl)
            line:append(" ")
            line:append(config.icons.square, diff_hl)
            line:append(" ")

            local lock_suffix = ""
            if q.paid_only then
                local lock_icon = config.auth.is_premium and config.icons.unlock
                    or config.icons.lock
                lock_suffix = " " .. lock_icon
            end

            local prefix_w = vim.api.nvim_strwidth(line:content())
            local suffix_w = vim.api.nvim_strwidth(lock_suffix)
            local avail_w = math.max(4, width - prefix_w - suffix_w - 1)
            local label = ("%s. %s"):format(q.frontend_id, utils.translate(q.title, q.title_cn))
            local title_hl = is_current and "leetcode_header" or nil

            line:append(truncate_str(label, avail_w), title_hl)

            if lock_suffix ~= "" then
                line:append(lock_suffix, "leetcode_medium")
            end

            return line
        end,
    })

    self.tree:render()
    ui_utils.buf_set_opts(self.bufnr, { modifiable = false, readonly = false })
end

---@param group_slug string
function StudyPlanSidebar:_focus_group(group_slug)
    if not (self.tree and self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        return
    end
    local total = vim.api.nvim_buf_line_count(self.bufnr)
    for lnum = 1, total do
        local node = self.tree:get_node(lnum)
        if node and node.kind == "group" and node.group.slug == group_slug then
            vim.api.nvim_win_set_cursor(self.winid, { lnum, 0 })
            return
        end
    end
end

---@param center? boolean
function StudyPlanSidebar:focus_current_or_unfinished(center)
    if not (self.tree and self.winid and vim.api.nvim_win_is_valid(self.winid)) then
        return
    end
    local total = vim.api.nvim_buf_line_count(self.bufnr)
    local cur_slug = current_question_slug()
    local first_unfinished_line = nil

    for lnum = 1, total do
        local node = self.tree:get_node(lnum)
        if node and node.kind == "question" then
            local q = node.question
            if cur_slug and q.title_slug == cur_slug then
                vim.api.nvim_win_set_cursor(self.winid, { lnum, 0 })
                if center then
                    vim.api.nvim_win_call(self.winid, function()
                        vim.cmd("normal! zz")
                    end)
                end
                return
            end
            if
                not first_unfinished_line
                and q.status ~= "ac"
                and (not q.paid_only or config.auth.is_premium)
            then
                first_unfinished_line = lnum
            end
        end
    end

    if first_unfinished_line then
        vim.api.nvim_win_set_cursor(self.winid, { first_unfinished_line, 0 })
        if center then
            vim.api.nvim_win_call(self.winid, function()
                vim.cmd("normal! zz")
            end)
        end
    end
end

---@param dir integer 1 for next, -1 for prev
function StudyPlanSidebar:jump_group(dir)
    if not (self.tree and self.winid and vim.api.nvim_win_is_valid(self.winid)) then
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
function StudyPlanSidebar:toggle_all(expand)
    if not self.tree then
        return
    end
    for _, node in ipairs(self.tree:get_nodes()) do
        if node.kind == "group" then
            self.collapsed[node.group.slug] = not expand
            if expand then
                node:expand()
            else
                node:collapse()
            end
        end
    end
    self.tree:render()
end

---@param q lc.cache.Question
function StudyPlanSidebar:jump_to_question(q)
    if q.paid_only and not config.auth.is_premium then
        return log.warn(t("Question is for premium users only"))
    end

    local cur_tabp = vim.api.nvim_get_current_tabpage()
    local matched_tab = nil
    for _, tab in ipairs(utils.question_tabs()) do
        if tab.question and tab.question.q and tab.question.q.title_slug == q.title_slug then
            matched_tab = tab
            if tab.tabpage == cur_tabp then
                break
            end
        end
    end

    if matched_tab then
        local plan_slug = q.study_plan_slug or (self.detail and self.detail.slug)
        if plan_slug and matched_tab.question.cache then
            matched_tab.question.cache.study_plan_slug = plan_slug
            if q.link then
                matched_tab.question.cache.link = q.link
            end
        end
        if
            matched_tab.tabpage ~= cur_tabp
            and vim.api.nvim_tabpage_is_valid(matched_tab.tabpage)
        then
            pcall(vim.api.nvim_set_current_tabpage, matched_tab.tabpage)
        end
        if matched_tab.question.winid and vim.api.nvim_win_is_valid(matched_tab.question.winid) then
            pcall(vim.api.nvim_set_current_win, matched_tab.question.winid)
        end
        return
    end

    require("leetcode-ui.question")(q):mount()
end

function StudyPlanSidebar:jump_next_unfinished()
    if not self.detail then
        return
    end
    local questions = self.detail.questions or {}
    if #questions == 0 then
        return
    end

    local cur_slug = current_question_slug()
    local start_idx = 0
    if cur_slug then
        for i, q in ipairs(questions) do
            if q.title_slug == cur_slug then
                start_idx = i
                break
            end
        end
    end

    for offset = 1, #questions do
        local idx = ((start_idx + offset - 1) % #questions) + 1
        local q = questions[idx]
        if q.status ~= "ac" and (not q.paid_only or config.auth.is_premium) then
            return self:jump_to_question(q)
        end
    end

    log.info(t("All questions in this study plan are completed"))
end

---@param detail lc.StudyPlan.Detail
---@param opts? { focus?: boolean }
function StudyPlanSidebar:open(detail, opts)
    opts = opts or {}
    if not self.detail or self.detail.slug ~= detail.slug then
        self.collapsed = {}
    end
    self.detail = detail
    self.active = true

    self:_setup_autocmds()
    self:_show_window(opts.focus)
    self:render_tree()
    self:focus_current_or_unfinished(true)
end

---@param slug string
---@param opts? { focus?: boolean, silent?: boolean }
function StudyPlanSidebar:open_by_slug(slug, opts)
    opts = opts or {}
    local study_plan = require("leetcode.api.study_plan")
    study_plan.detail(slug, function(detail, err)
        if err or not detail then
            if not opts.silent then
                log.err(err)
            end
            return
        end
        study_plan.set_current_slug(detail.slug)
        self:open(detail, { focus = opts.focus })
    end, { silent = opts.silent })
end

function StudyPlanSidebar:close()
    self.active = false
    self:_hide_window()
end

---@param detail lc.StudyPlan.Detail
function StudyPlanSidebar:_apply_detail(detail)
    self.detail = detail
    if self.active and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        local cursor_ok, cursor = pcall(vim.api.nvim_win_get_cursor, self.winid)
        self:render_tree()
        if cursor_ok and self.bufnr and vim.api.nvim_buf_is_valid(self.bufnr) then
            local max_lnum = vim.api.nvim_buf_line_count(self.bufnr)
            pcall(vim.api.nvim_win_set_cursor, self.winid, {
                math.min(cursor[1], max_lnum),
                cursor[2],
            })
        end
    end
end

---@param silent? boolean
function StudyPlanSidebar:refresh(silent)
    local study_plan = require("leetcode.api.study_plan")
    local slug = (self.detail and self.detail.slug) or study_plan.get_current_slug()
    if not slug then
        return
    end

    study_plan.detail(slug, function(detail, err)
        if err or not detail then
            if not silent then
                log.err(err)
            end
            return
        end
        self:_apply_detail(detail)
    end, { silent = silent })
end

---@param slug string
---@param title_slug string
---@param attempt? integer
function StudyPlanSidebar:_sync_solved(slug, title_slug, attempt)
    local delays = { 800, 1200, 2000 }
    attempt = attempt or 1
    local delay = delays[attempt]
    if not delay then
        return
    end

    vim.defer_fn(function()
        if not self.detail or self.detail.slug ~= slug then
            return
        end
        local study_plan = require("leetcode.api.study_plan")
        study_plan.detail(slug, function(detail, err)
            if err or not detail or not self.detail or self.detail.slug ~= slug then
                return
            end

            local confirmed = false
            for _, q in ipairs(detail.questions or {}) do
                if q.title_slug == title_slug and q.status == "ac" then
                    confirmed = true
                    break
                end
            end

            if confirmed or attempt >= #delays then
                self:_apply_detail(detail)
            else
                self:_sync_solved(slug, title_slug, attempt + 1)
            end
        end, { silent = true })
    end, delay)
end

---@param title_slug string
---@param plan_slug? string
function StudyPlanSidebar:mark_solved(title_slug, plan_slug)
    if not (self.detail and title_slug) then
        return
    end
    if plan_slug and plan_slug ~= "" and self.detail.slug ~= plan_slug then
        return
    end

    local matched = false
    for _, q in ipairs(self.detail.questions or {}) do
        if q.title_slug == title_slug then
            matched = true
            if q.status ~= "ac" then
                if q.status == "past_ac" and self.detail.past_solved_num > 0 then
                    self.detail.past_solved_num = self.detail.past_solved_num - 1
                end
                q.status = "ac"
                self.detail.finished_num = (self.detail.finished_num or 0) + 1
            end
        end
    end

    if not matched then
        return
    end

    for _, g in ipairs(self.detail.groups or {}) do
        local g_ac, g_past = 0, 0
        for _, q in ipairs(g.questions or {}) do
            if q.status == "ac" then
                g_ac = g_ac + 1
            elseif q.status == "past_ac" then
                g_past = g_past + 1
            end
        end
        g.finished_num = g_ac
        g.past_solved_num = g_past
    end

    if self.active and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        self:render_tree()
    end

    self:_sync_solved(self.detail.slug, title_slug, 1)
end

function StudyPlanSidebar:switch_plan()
    local study_plan = require("leetcode.api.study_plan")
    local picker = require("leetcode.picker")
    study_plan.list(function(plans, err)
        if err or not plans then
            return log.err(err)
        end
        picker.study_plan(plans, {
            _on_select = function(plan)
                self:open_by_slug(plan.slug, { focus = true })
            end,
        })
    end, true)
end

---@param opts? { slug?: string, focus?: boolean }
function StudyPlanSidebar:toggle(opts)
    opts = opts or {}
    if opts.slug and opts.slug ~= "" then
        return self:open_by_slug(opts.slug, { focus = opts.focus ~= false })
    end

    if self.active and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        return self:close()
    end

    local study_plan = require("leetcode.api.study_plan")
    local slug = (self.detail and self.detail.slug) or study_plan.get_current_slug()
    if slug then
        return self:open_by_slug(slug, { focus = opts.focus ~= false })
    end

    self:switch_plan()
end

---@param opts? { slug?: string }
function StudyPlanSidebar:focus(opts)
    opts = opts or {}
    if self.active and self.winid and vim.api.nvim_win_is_valid(self.winid) then
        pcall(vim.api.nvim_set_current_win, self.winid)
        return
    end
    self:toggle({ slug = opts.slug, focus = true })
end

function StudyPlanSidebar:init()
    local sidebar_cfg = (config.user.study_plan and config.user.study_plan.sidebar) or {}
    StudyPlanSidebar.super.init(self, {
        relative = "editor",
        position = sidebar_cfg.position or "right",
        size = sidebar_cfg.width or 36,
        enter = false,
        focusable = true,
    })

    self.detail = nil
    self.tree = nil
    self.active = false
    self.collapsed = {}
    self._autocmds_registered = false
end

---@return lc.ui.StudyPlanSidebar
function StudyPlanSidebar.get()
    if not _Lc_state.study_plan_sidebar then
        _Lc_state.study_plan_sidebar = StudyPlanSidebar()
    end
    return _Lc_state.study_plan_sidebar
end

return StudyPlanSidebar
