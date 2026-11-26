-- This addon's table reads through to the frame kit's, and from there to the base addon's, so its files use AUI as the
-- base's do. What they assign stays in this table.
setmetatable(select(2, ...), { __index = AeonUIFrameKit })
