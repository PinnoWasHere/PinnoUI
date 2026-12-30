-- What a test or a tool reads from a Settings window, put on T: T.label and T.sections. The runner and tools/ownership.lua use it.

return function(T)
    -- A settings control's label as its page declares it. A number draws its unit apart from the label
    -- (Controls.SplitUnit), so the font string alone would lose it.
    function T.label(c)
        if not c.unit then return c.label:GetText() end
        if type(c.o.label) == "function" then return c.o.label() end
        return c.o.label
    end

    -- A Settings window's sections, one handle each in order: text:GetText() is its label, and its
    -- OnClick script picks it as the section Hinge does (the Hinge's own set, Workspace.SelectTab).
    function T.sections(win)
        local out = {}
        for i, ch in ipairs(win.sections.o.choices()) do
            local label = ch[2]
            local pick = function() win.sections.o.set(ch[1]) end
            out[i] = { index = i, text = { GetText = function() return label end }, GetScript = function() return pick end }
        end
        return out
    end
end
