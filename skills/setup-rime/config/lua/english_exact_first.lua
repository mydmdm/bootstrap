local function filter(input, env)
    local exact_eng, normal, comp_eng = {}, {}, {}
    local raw_input = env.engine.context.input or ""
    local clean_input = raw_input:gsub("[^%w%p]", ""):lower()

    for cand in input:iter() do
        if cand.text:match("^[%w%p%s]+$") then
            local clean_text = cand.text:gsub("%s+", ""):lower()
            local group = clean_input ~= "" and clean_text == clean_input and exact_eng or comp_eng
            table.insert(group, cand)
        else
            table.insert(normal, cand)
        end
    end

    if #exact_eng == 0 and #raw_input >= 2 and raw_input:match("^[%a][%w%-]*$") then
        table.insert(normal, Candidate("raw_eng", 0, #raw_input, raw_input, ""))
    end

    for _, group in ipairs({exact_eng, normal, comp_eng}) do
        for _, cand in ipairs(group) do
            yield(cand)
        end
    end
end

return filter
