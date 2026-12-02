local log = require("leetcode.logger")
local t = require("leetcode.translator")
local plan_picker = require("leetcode.picker.study_plan")

local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values

local entry_display = require("telescope.pickers.entry_display")
local actions = require("telescope.actions")
local action_state = require("telescope.actions.state")

local displayer = entry_display.create({
    separator = " ",
    items = {
        { width = 1 },
        { remaining = true },
        { remaining = true },
        { remaining = true },
    },
})

local function entry_maker(item)
    return {
        value = item.value,
        display = function()
            return displayer(item.entry)
        end,
        ordinal = plan_picker.ordinal(item.value),
    }
end

local theme = require("telescope.themes").get_dropdown({
    layout_config = {
        width = plan_picker.width,
        height = plan_picker.height,
    },
})

return function(plans, opts)
    local items = plan_picker.items(plans)

    pickers
        .new(theme, {
            prompt_title = t("Select a Study Plan"),
            finder = finders.new_table({
                results = items,
                entry_maker = entry_maker,
            }),
            sorter = conf.generic_sorter(theme),
            attach_mappings = function(prompt_bufnr)
                actions.select_default:replace(function()
                    local selection = action_state.get_selected_entry()
                    if not selection then
                        log.warn("No selection")
                        return
                    end
                    plan_picker.select(selection.value, opts, function()
                        actions.close(prompt_bufnr)
                    end)
                end)
                return true
            end,
        })
        :find()
end
