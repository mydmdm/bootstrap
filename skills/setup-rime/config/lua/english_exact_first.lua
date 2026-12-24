local function filter(input, env)
    local exact_eng, normal, comp_eng = {}, {}, {}
    local raw_input = env.engine.context.input or ""
    local clean_input = raw_input:gsub("[^%w%-]", ""):lower()

    for cand in input:iter() do
        if cand.text:match("^[%w%p%s]+$") then
            local clean_text = cand.text:gsub("%s+", ""):lower()
            local group = clean_input ~= "" and clean_text == clean_input and exact_eng or comp_eng
            table.insert(group, cand)
        else
            table.insert(normal, cand)
        end
    end

    for _, group in ipairs({exact_eng, normal, comp_eng}) do
        for _, cand in ipairs(group) do
            yield(cand)
        end
    end
end

return filter
