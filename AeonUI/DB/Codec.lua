local AUI = select(2, ...)

local L = AUI.L

-- The saved root's version, which a profile string names after the addon's.
local VERSION = 1

---Turns a profile's saved changes into a string and back: CBOR, Deflate and Base64 behind a prefix that names the
---addon and the version. The only file that calls `C_EncodingUtil`.
---@class AUICodec
local Codec = {}
AUI.Codec = Codec

---@param payload string what follows the prefix
---@return any value what the string holds
local function Unpack(payload)
	local compressed = C_EncodingUtil.DecodeBase64(payload)
	local packed = C_EncodingUtil.DecompressString(compressed, Enum.CompressionMethod.Deflate)

	return C_EncodingUtil.DeserializeCBOR(packed)
end

---Returns a profile's saved changes as a string.
---@param changes table
---@return string
function Codec:Encode(changes)
	local packed = C_EncodingUtil.SerializeCBOR(changes)
	local compressed = C_EncodingUtil.CompressString(packed, Enum.CompressionMethod.Deflate)

	return ("AUI!%d!%s"):format(VERSION, C_EncodingUtil.EncodeBase64(compressed))
end

---Returns the saved changes a string holds, as decoded: no value is checked against a setting.
---@param text string
---@return table? changes nil when the string cannot be read
---@return string? reason why it cannot
function Codec:Decode(text)
	local version, payload = text:match("^AUI!(%d+)!(.+)$")

	if not version then
		return nil, L["This is not an AeonUI profile string."]
	elseif tonumber(version) --[[@as number]] > VERSION then
		return nil, L["This profile string was made by a newer version of AeonUI."]
	end

	-- A step that is given what it cannot read raises an error or returns nothing, which the next step refuses.
	local ok, changes = pcall(Unpack, payload)

	if not ok or type(changes) ~= "table" then
		return nil, L["This profile string is damaged."]
	end

	return changes
end
