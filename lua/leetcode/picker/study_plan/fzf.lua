local fzf = require("fzf-lua")
local t = require("leetcode.translator")
local plan_picker = require("leetcode.picker.study_plan")
local Picker = require("leetcode.picker")

local deli = "\t"

return function(plans, opts)
    local items = plan_picker.items(plans)
    local by_slug = {}

    for i, item in ipairs(items) do
        by_slug[item.value.slug] = item.value
        items[i] = Picker.normalize({ item })[1] .. deli .. item.value.slug
    end

    fzf.fzf_exec(items, {
        prompt = t("Select a Study Plan") .. "> ",
        winopts = {
            height = plan_picker.height,
            width = plan_picker.width,
        },
        fzf_opts = {
            ["--delimiter"] = deli,
            ["--nth"] = "1",
            ["--with-nth"] = "1",
        },
        actions = {
            ["default"] = function(selected)
                local slug = Picker.hidden_field(selected[1], deli)
                local plan = by_slug[slug]
                if plan then
                    plan_picker.select(plan, opts)
                end
            end,
        },
    })
end
