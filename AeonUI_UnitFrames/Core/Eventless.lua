local AUI, UF = AeonUI, select(2, ...)

---Does nothing, in place of oUF's own. oUF would update a frame whose unit has no events, such as the target's target,
---from an `OnUpdate` that is made for the first such frame and runs for the rest of the session. The frame's feature
---updates it instead.
function UF.oUF:HandleEventlessUnit() end
