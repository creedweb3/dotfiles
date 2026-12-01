-- The file list in the wallpaper palette: each icon takes its file type's colour from theme.toml
-- [filetype] (folders accent, media accent2, archives light accent, other files dim) instead of
-- yazi's built-in brand colours, and names stay in the plain text colour. The hovered row keeps
-- yazi's normal highlight. Only colours change: glyphs stay as they are.
local default_icon, default_style = Entity.icon, Entity.style

function Entity:icon()
	local ok, icon = pcall(function()
		return th.icon:match(self._file, { hovered = self._file.is_hovered })
	end)
	if not ok then
		return default_icon(self) -- yazi changed its internals: fall back to its own icons
	elseif not icon then
		return ""
	elseif self._file.is_hovered then
		return icon.text .. " "
	end
	return ui.Line(icon.text .. " "):style(self._file:style() or ui.Style())
end

function Entity:style()
	if self._file.is_hovered then
		return default_style(self)
	end
	return ui.Style()
end
