-- SettingsManager: keyboard layout, volumes and subtitles, saved between sessions.
-- (Language lives in Localization.) Audio volume reaches every AudioSource tagged Music or Sfx.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): applyAudio, getVersion, isAzerty, getLayout, setLayout, getMaster,
--   getMusic, getSfx, setMaster, setMusic, setSfx, getSubtitles, setSubtitles
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local layout = "azerty"
local master, music, sfx = 1.0, 0.7, 0.9
local subtitles = true
local version = 1

function awake()
  layout = Storage.GetString("settings.layout", "azerty")
  master = Storage.GetNumber("settings.master", 1.0)
  music = Storage.GetNumber("settings.music", 0.7)
  sfx = Storage.GetNumber("settings.sfx", 0.9)
  subtitles = Storage.GetBool("settings.subtitles", true)
end

function start() applyAudio() end

function applyAudio()
  for _, tag in ipairs({ "Music", "Sfx" }) do
    local mult = master * (if tag == "Music" then music else sfx)
    local n = go.GetGameObjectWithTagCount(tag)
    for i = 0, n - 1 do
      local o = go.GetGameObjectWithTagAt(tag, i)
      local a = o and o:GetComponent("AudioSource")
      if a then
        local base = o:GetUserData("baseVolume")
        if base == nil then base = a.volume; o:SetUserData("baseVolume", base) end
        a.volume = base * mult
      end
    end
  end
end

local function changed() version = version + 1 end

function getVersion() return version end
function isAzerty() return layout == "azerty" end
function getLayout() return layout end
function setLayout(l) layout = l; Storage.SetString("settings.layout", l); changed() end
function getMaster() return master end
function getMusic() return music end
function getSfx() return sfx end
function setMaster(v) master = v; Storage.SetNumber("settings.master", v); applyAudio(); changed() end
function setMusic(v) music = v; Storage.SetNumber("settings.music", v); applyAudio(); changed() end
function setSfx(v) sfx = v; Storage.SetNumber("settings.sfx", v); applyAudio(); changed() end
function getSubtitles() return subtitles end
function setSubtitles(on) subtitles = on; Storage.SetBool("settings.subtitles", on); changed() end
