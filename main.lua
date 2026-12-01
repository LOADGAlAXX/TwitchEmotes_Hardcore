function hardcore_startup()
    local suggestions = {};
    local i = 1;
    
    for k, v in pairs(hardcore_emotes) do
        TwitchEmotes:AddEmote(k, k, v);
        suggestions[i] = k;
        i = i + 1;
    end
    
    -- Check if judhead_emotes exists before using it
    if judhead_emotes then
        for k, v in pairs(judhead_emotes) do
            TwitchEmotes:AddEmote(k, k, v);
            suggestions[i] = k;
            i = i + 1;
        end
    end
    
    hardcore_initsuggestions(suggestions);
end

function hardcore_concat(t1, t2)
    for i=1,#t2 do
        t1[#t1+1] = t2[i]
    end
    return t1
end

function hardcore_initsuggestions(suggestions)
    if AllTwitchEmoteNames == nil
        or Emoticons_Settings == nil
        or Emoticons_RenderSuggestionFN == nil
        or not Emoticons_Settings["ENABLE_AUTOCOMPLETE"] then
        return;
    end

    -- Autocomplete is optional. Some clients may not expose this API.
    if type(SetupAutoComplete) ~= "function" then
        return;
    end

    hardcore_concat(suggestions, AllTwitchEmoteNames);
    table.sort(suggestions);

    local chatWindowCount = tonumber(NUM_CHAT_WINDOWS) or 0;
    for i = 1, chatWindowCount do
        local frame = _G["ChatFrame"..i];
        local editBox = frame and frame.editBox;

        -- A chat window may be unavailable or not fully initialized yet.
        if editBox then
            local maxButtonCount = 20;

            SetupAutoComplete(editBox, suggestions, maxButtonCount, {
                perWord = true,
                activationChar = ':',
                closingChar = ':',
                minChars = 2,
                fuzzyMatch = true,
                onSuggestionApplied = function(suggestion)
                    if UpdateEmoteStats ~= nil then
                        UpdateEmoteStats(suggestion, true, false, false);
                    end
                end,
                renderSuggestionFN = Emoticons_RenderSuggestionFN,
                suggestionBiasFN = function(suggestion, text)
                    --Bias the sorting function towards the most autocompleted emotes
                    if TwitchEmoteStatistics ~= nil and TwitchEmoteStatistics[suggestion] ~= nil then
                        return TwitchEmoteStatistics[suggestion][1] * 5
                    end
                    return 0;
                end,
                interceptOnEnterPressed = true,
                addSpace = true,
                useTabToConfirm = Emoticons_Settings["AUTOCOMPLETE_CONFIRM_WITH_TAB"],
                useArrowButtons = true,
            });
        end
    end
end

function hardcore_dump()
    local str = ""
    local i = 0
    
    for k, v in pairs(hardcore_emotes) do
        str = str .. "|Htel:name = " .. k .. "\npath = " .. v .. "|h|T" .. v .. "|t|h "
        i = i + 1
        if i == 8 then
            print(str)
            str = ""
            i = 0
        end
    end
    
    if i > 0 then
        print(str)
    end
    
    -- Check if judhead_emotes exists before using it
    if judhead_emotes then
        for k, v in pairs(judhead_emotes) do
            str = str .. "|Htel:name = " .. k .. "\npath = " .. v .. "|h|T" .. v .. "|t|h "
            i = i + 1
            if i == 8 then
                print(str)
                str = ""
                i = 0
            end
        end
        
        if i > 0 then
            print(str)
        end
    end
end

local function escpattern(x)
    return (x:gsub('%%', '%%%%')
             :gsub('^%^', '%%^')
             :gsub('%$$', '%%$')
             :gsub('%(', '%%(')
             :gsub('%)', '%%)')
             :gsub('%.', '%%.')
             :gsub('%[', '%%[')
             :gsub('%]', '%%]')
             :gsub('%*', '%%*')
             :gsub('%+', '%%+')
             :gsub('%-', '%%-')
             :gsub('%?', '%%?'))
end

function TwitchEmotesAnimator_UpdateEmoteInFontString(fontstring, widthOverride, heightOverride)
    if not fontstring then
        return;
    end

    -- Protect the read as well: client builds can differ in how chat text is exposed.
    local getTextOK, txt = pcall(fontstring.GetText, fontstring);
    if not getTextOK then
        return;
    end

    -- WoW may return secret/protected chat text during combat.
    -- Only skip that specific text; normal strings continue through animation.
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, txt);
        if ok and secret then
            return;
        end
    end

    if type(txt) ~= "string" or txt == "" then
        return;
    end

    if type(TwitchEmotes_animation_metadata) ~= "table"
        or type(TwitchEmotes_GetCurrentFrameNum) ~= "function"
        or type(TwitchEmotes_BuildEmoteFrameString) ~= "function" then
        return;
    end

    for emoteTextureString in txt:gmatch("(|TInterface\\AddOns\\TwitchEmotes.-|t)") do
        local imagepath = emoteTextureString:match("|T(Interface\\AddOns\\TwitchEmotes.-tga).-|t");
        local animdata = imagepath and TwitchEmotes_animation_metadata[imagepath];

        if type(animdata) == "table"
            and type(animdata.frameWidth) == "number"
            and type(animdata.frameHeight) == "number"
            and animdata.frameHeight > 0 then
            local framenum = TwitchEmotes_GetCurrentFrameNum(animdata);
            local nTxt;


            if type(TwitchEmotes_BuildEmoteFrameStringWithDimensions) == "function"
                and widthOverride ~= 16
                and animdata.frameWidth > 32
                and type(heightOverride) == "number"
                and heightOverride > 0 then

                local aspectRatio = animdata.frameWidth / animdata.frameHeight;
                local displayHeight = heightOverride;
                local displayWidth = math.floor(displayHeight * aspectRatio + 0.5);

                nTxt = txt:gsub(
                    escpattern(emoteTextureString),
                    TwitchEmotes_BuildEmoteFrameStringWithDimensions(
                        imagepath, animdata, framenum, displayHeight, displayWidth
                    )
                );
            elseif type(TwitchEmotes_BuildEmoteFrameStringWithDimensions) == "function"
                and type(widthOverride) == "number" and widthOverride > 0
                and type(heightOverride) == "number" and heightOverride > 0 then

                nTxt = txt:gsub(
                    escpattern(emoteTextureString),
                    TwitchEmotes_BuildEmoteFrameStringWithDimensions(
                        imagepath, animdata, framenum, widthOverride, heightOverride
                    )
                );
            else
                -- Keep the emote's native dimensions when no valid override
                -- was supplied, while still replacing its animation frame.
                nTxt = txt:gsub(
                    escpattern(emoteTextureString),
                    TwitchEmotes_BuildEmoteFrameString(imagepath, animdata, framenum)
                );
            end

            if fontstring.messageInfo ~= nil then
                fontstring.messageInfo.message = nTxt;
            end

            fontstring:SetText(nTxt);
            txt = nTxt;
        end
    end
end

hardcore_startup();

do
    local HardcoreAnimationDriver = CreateFrame("Frame")
    local hardcoreElapsed = 0
    local chattynatorElapsed = 1
    local hookedChattynatorFrames = setmetatable({}, { __mode = "k" })
    local hookedMirrorFrames = setmetatable({}, { __mode = "k" })

    local function Hardcore_UpdateLine(line, width, height)
        if not line or (line.IsForbidden and line:IsForbidden()) then return end
        if type(TwitchEmotesAnimator_UpdateEmoteInFontString) ~= "function" then return end

        local ok, txt = pcall(line.GetText, line)
        if not ok then return end

        if type(issecretvalue) == "function" then
            local secretOK, isSecret = pcall(issecretvalue, txt)
            if not secretOK or isSecret then return end
        end

        if type(txt) ~= "string" then return end
        if not txt:find("Interface\\AddOns\\TwitchEmotes_Hardcore\\emotes\\", 1, true) then return end

        pcall(TwitchEmotesAnimator_UpdateEmoteInFontString, line, width, height)
    end

    local function Hardcore_UpdateVisibleLines(frame, width, height)
        if not frame or (frame.IsForbidden and frame:IsForbidden()) then return end
        if frame.IsShown and not frame:IsShown() then return end

        local lines = frame.visibleLines
        if type(lines) ~= "table" then return end

        for i = 1, #lines do
            local line = lines[i]
            if line and (not line.IsShown or line:IsShown()) then
                Hardcore_UpdateLine(line, width, height)
            end
        end
    end

    local function Hardcore_GetEllesmereMirror(source)
        local modules = EllesmereUI and EllesmereUI._ModuleNS
        local module = type(modules) == "table" and modules.EllesmereUIChat
        local windows = type(module) == "table" and module._chatWins
        local window = type(windows) == "table" and windows[source]
        local mirror = type(window) == "table" and window.smf

        if type(mirror) == "table"
            and type(mirror.IsShown) == "function"
            and not (mirror.IsForbidden and mirror:IsForbidden())
            and mirror:IsShown()
            and type(mirror.visibleLines) == "table" then
            return mirror
        end
        return nil
    end

    local function Hardcore_UpdateBlizzardAndEllesmere()
        if type(CHAT_FRAMES) ~= "table" then return end

        for _, frameName in ipairs(CHAT_FRAMES) do
            local source = _G[frameName]
            if source and not (source.IsForbidden and source:IsForbidden()) then
                local mirror = Hardcore_GetEllesmereMirror(source)
                if mirror then
                    if not hookedMirrorFrames[mirror]
                        and type(mirror.AddOnDisplayRefreshedCallback) == "function" then
                        hookedMirrorFrames[mirror] = true
                        pcall(mirror.AddOnDisplayRefreshedCallback, mirror, function()
                            if Emoticons_Settings and Emoticons_Settings["ENABLE_ANIMATEDEMOTES"] then
                                Hardcore_UpdateVisibleLines(mirror)
                            end
                        end)
                    end
                    -- Keep Ellesmere's own texture dimensions.
                    Hardcore_UpdateVisibleLines(mirror)
                else
                    Hardcore_UpdateVisibleLines(source, 28, 28)
                end
            end
        end
    end

    local function Hardcore_UpdateChattynator()
        local api = Chattynator and Chattynator.API
        if type(api) ~= "table" or type(api.GetHyperlinkHandler) ~= "function" then return end

        local ok, handler = pcall(api.GetHyperlinkHandler)
        if not ok or not handler or (handler.IsForbidden and handler:IsForbidden()) then return end
        if type(handler.GetChildren) ~= "function" then return end

        local childrenOK, children = pcall(function()
            return { handler:GetChildren() }
        end)
        if not childrenOK then return end

        for _, window in ipairs(children) do
            if window and not (window.IsForbidden and window:IsForbidden()) then
                local frame = window.ScrollingMessages
                if frame and type(frame.Render) == "function"
                    and type(frame.visibleLines) == "table"
                    and not (frame.IsForbidden and frame:IsForbidden()) then

                    if not hookedChattynatorFrames[frame] then
                        hookedChattynatorFrames[frame] = true
                        pcall(hooksecurefunc, frame, "Render", function()
                            if Emoticons_Settings and Emoticons_Settings["ENABLE_ANIMATEDEMOTES"] then
                                Hardcore_UpdateVisibleLines(frame)
                            end
                        end)
                    end
                    -- Keep Chattynator's own texture dimensions.
                    Hardcore_UpdateVisibleLines(frame)
                end
            end
        end
    end

    HardcoreAnimationDriver:SetScript("OnUpdate", function(self, elapsed)
        if not Emoticons_Settings or not Emoticons_Settings["ENABLE_ANIMATEDEMOTES"] then return end

        hardcoreElapsed = hardcoreElapsed + elapsed
        chattynatorElapsed = chattynatorElapsed + elapsed
        if hardcoreElapsed < 0.033 then return end
        hardcoreElapsed = 0

        Hardcore_UpdateBlizzardAndEllesmere()
        if chattynatorElapsed >= 1 then
            chattynatorElapsed = 0
            Hardcore_UpdateChattynator()
        end
    end)
end
