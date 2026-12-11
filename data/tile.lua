---@type AdoreInit
local Adore = require ""
local Object = Adore.Resources("Object")

---@class Tile: Object
---@overload fun(): Tile
local Tile = Object:extend()
Tile.CLASS_NAME = "Tile"
---@type TextureSource?
Tile.tSource = nil
Tile.offsetX = 0
Tile.offsetY = 0
Tile.flippedH = false
Tile.flippedV = false
---@type integer[] # An array
Tile.shape = nil
Tile.category = 0

function Tile._addDefinition(entry)
	entry:newAssetPath("tSource", "TextureLoader")
	entry:newNumber("offsetX")
	entry:newNumber("offsetX")
	entry:newBoolean("flippedH", false)
	entry:newBoolean("flippedV", false)
	entry:newArray(
		"shape",
		entry:skip():newNumber("position"):last()
	)
	entry:newInteger("category", nil, 0, 65535)
end

return Tile
