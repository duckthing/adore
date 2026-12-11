---@type AdoreInit
local Adore = require ""
local Object = Adore.Resources("Object")
local Tile = Adore.Resources("Tile")
local floor = math.floor
local tclear = Adore.Common("Structures").tableClear

---@class TileSet: Object
---@overload fun(): TileSet
local TileSet = Object:extend()
TileSet.CLASS_NAME = "TileSet"

function TileSet:new()
	TileSet.super.new(self)
	---@type Tile[] # An array of Tiles
	self.tiles = {}
end

---Generates tiles from a TextureSource, with a given width and height
---@param tSource TextureSource
---@param tileWidth integer
---@param tileHeight integer
function TileSet:generate(tSource, tileWidth, tileHeight)
	local tx, ty, tw, th = tSource.quad:getViewport()
	local totalColumns, totalRows = floor(tw / tileWidth), floor(th / tileHeight)
	local tiles = self.tiles
	tclear(tiles)

	local texture = tSource.texture
	local i = 1
	local collisionPoints = {
		0, 0,
		tileWidth, 0,
		tileWidth, tileHeight,
		0, tileHeight
	}

	-- Create each tile
	for y = 1, totalRows do
		for x = 1, totalColumns do
			local tile = Tile()
			tiles[i] = tile
			tile.tSource = {
				texture = texture,
				quad = love.graphics.newQuad(
					tx + (x - 1) * tileWidth,
					ty + (y - 1) * tileHeight,
					tileWidth, tileHeight,
					texture
				),
			}
			tile.shape = collisionPoints
			i = i + 1
		end
	end
end

function TileSet._addDefinition(entry)
	entry:newMap(
		"tiles",
		entry:skip():newAny("key"):last(),
		entry:skip():newObject("tile", "Tile"):last()
	)
end

return TileSet
