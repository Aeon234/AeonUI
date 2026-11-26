-- This addon's table reads through to the base addon's, so its files use AUI as the base's do. It is published as
-- AeonUIFrameKit for the addons that depend on it to read through; what its files assign stays in this table.
local kit = select(2, ...)

setmetatable(kit, { __index = AeonUI })
AeonUIFrameKit = kit
