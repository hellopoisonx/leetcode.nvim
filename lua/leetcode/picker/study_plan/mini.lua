local log = require("leetcode.logger")
local t = require("leetcode.translator")
local plan_picker = require("leetcode.picker.study_plan")

local picker = require("mini.pick")

return function(plans, opts)
    local plan_items = plan_picker.items(plans)
    local ns_id = vim.api.nvim_create_namespace("MiniPick LeetCode StudyPlan Picker")
    local finder_items = {}
    local completed = false

    for _, item in ipairs(plan_items) do
        table.insert(finder_items, {
            entry = item.entry,
            text = plan_picker.ordinal(item.value),
            item = item,
        })
    end

    local res = picker.start({
        source = {
            items = finder_items,
            name = t("Select a Study Plan"),
            choose = function(item)
                if completed then
                    return
                end
                completed = true
                vim.schedule(function()
                    plan_picker.select(item.item.value, opts)
                end)
            end,
            show = function(buf_id, items)
                require("leetcode.picker.mini_pick_utils").show_items(buf_id, ns_id, items)
            end,
        },
        window = {
            config = {
                width = plan_picker.width,
                height = math.floor(vim.o.lines * plan_picker.height),
            },
        },
    })

    if res == nil then
        if completed then
            return
        end
        completed = true
        log.warn("No selection")
    end
end
