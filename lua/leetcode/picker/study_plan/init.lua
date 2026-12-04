local config = require("leetcode.config")
local log = require("leetcode.logger")
local t = require("leetcode.translator")

---@class leet.Picker.StudyPlan
local P = {}

P.width = 100
P.height = 0.6

---@param plan lc.StudyPlan.Item
local function display_status(plan)
    if plan.premium_only and not config.auth.is_premium then
        return config.icons.hl.lock
    end
    if plan.on_going then
        if
            plan.finished_num
            and plan.question_num > 0
            and plan.finished_num >= plan.question_num
        then
            return config.icons.hl.status.ac
        end
        return { config.icons.caret.right, "leetcode_easy" }
    end
    return { " " }
end

---@param plan lc.StudyPlan.Item
function P.entry(plan)
    local count = plan.finished_num ~= nil
            and ("(%d/%d)"):format(plan.finished_num, plan.question_num)
        or ("(%d)"):format(plan.question_num)

    local meta = plan.category ~= "" and ("[%s]"):format(plan.category) or ""
    if plan.highlight and plan.highlight ~= "" then
        meta = meta ~= "" and (meta .. " " .. plan.highlight) or plan.highlight
    end

    return {
        display_status(plan),
        { plan.name },
        { count, "leetcode_ref" },
        { meta, "leetcode_alt" },
    }
end

---@param plan lc.StudyPlan.Item
function P.ordinal(plan)
    return ("%s %s %s %s"):format(
        plan.name or "",
        plan.slug or "",
        plan.category or "",
        plan.highlight or ""
    )
end

---@param content lc.StudyPlan.Item[]
function P.items(content)
    return vim.tbl_map(function(item)
        return { entry = P.entry(item), value = item }
    end, content)
end

---@param selection lc.StudyPlan.Item
---@param opts? table
---@param close? function
function P.select(selection, opts, close)
    if selection.premium_only and not config.auth.is_premium then
        return log.warn(t("Study plan is for premium users only"))
    end
    if close then
        close()
    end
    if opts and opts._on_select then
        return opts._on_select(selection)
    end
    require("leetcode.command").open_study_plan(selection.slug, opts)
end

return P
