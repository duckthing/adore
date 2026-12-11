---@type AdoreInit
local Adore = require ""
local Node2d = Adore.Nodes("Node2d")
local Structures = Adore.Common("Structures")
local tnew, tclear = Structures.tableNew, Structures.tableClear
local floor, ceil = math.floor, math.ceil

---@class TileMap: Node2d
---@field super Node2d
---@overload fun(x: number?, y: number?): TileMap
local TileMap = Node2d:extend()
TileMap.CLASS_NAME = "TileMap"
---@type integer # How many cells are in one row; don't edit at runtime
TileMap.HORIZONTAL_CELLS = 8
---@type integer # How many cells are in one columns; don't edit at runtime
TileMap.VERTICAL_CELLS = 8

---Creates an optimized array for storing tile data
---@type fun(width: integer, height: integer, numberOnly: boolean?): number[]
local createTileData

function TileMap:new(x, y)
	TileMap.super.new(self, x, y)

	self.body = Adore.Nodes("StaticBody")()
	self:addChild(self.body)

	---@type integer, integer # The dimensions each tile is intended to fit inside of
	self._tileWidth, self._tileHeight = 16, 16
	---@type TileSet?
	self._tileSet = nil
	---@type integer[][] # `chunks[y][x]`
	self._tileChunks = {}
	---@type {[love.Texture]: love.SpriteBatch}[][] # `chunks[y][x][texture]`
	self._batchChunks = {}
	---@type boolean # If the TileMap is queued to rebuild itself
	self._queuedRebuild = false
end

---Creates a new TileSet for this TileMap
---@return TileSet
function TileMap:createTileSet()
	local tileSet = Adore.Resources("TileSet")()
	self._tileSet = tileSet
	return tileSet
end

---Sets the TileSet this TileMap will use for looking up data
---@param tileSet TileSet
function TileMap:setTileSet(tileSet)
	self._tileSet = tileSet
end

---Copies the tile data into this TileMap
---@param tiles integer[][]
---@param offsetX integer?
---@param offsetY integer?
function TileMap:pasteTiles(tiles, offsetX, offsetY)
	offsetX, offsetY = offsetX or 0, offsetY or 0
	for y = 1, #tiles do
		local row = tiles[y]
		for x = 1, #row do
			self:setTile(x + offsetX, y + offsetY, row[x])
		end
	end
end

---Converts from the relative tile position to the chunk it is contained inside of.
---* Assuming chunks are 8 wide and 8 tall...
---  * Tile (6, 7) => Chunk (1, 1)
---  * Tile (20, 50) => Chunk (3, 7)
---  * Tile (0, 0) => Chunk (0, 0)
---@param tileX integer
---@param tileY integer
---@return integer chunkX
---@return integer chunkY
---@return integer localTileX
---@return integer localTileY
function TileMap:tileToChunk(tileX, tileY)
	local w, h = self.HORIZONTAL_CELLS, self.VERTICAL_CELLS
	local chunkX, chunkY = ceil(tileX / w), ceil(tileY / h)
	return chunkX, chunkY, floor(tileX) - (chunkX - 1) * w , floor(tileY) - (chunkY - 1) * h
end

---Converts from a chunk position to its first tile position
---@param chunkX integer
---@param chunkY integer
---@return integer tileX
---@return integer tileY
function TileMap:chunkToTile(chunkX, chunkY)
	local w, h = self.HORIZONTAL_CELLS, self.VERTICAL_CELLS
	return ceil(chunkX * w), ceil(chunkY * h)
end

---Converts (X, Y) to a flat index
---@param localTileX integer
---@param localTileY integer
---@return integer index
function TileMap:localTileToIndex(localTileX, localTileY)
	return (localTileY - 1) * self.HORIZONTAL_CELLS + localTileX
end

---Gets (or creates) a chunk, rounded down
---@param chunkX integer
---@param chunkY integer
---@return integer[] tchunk
function TileMap:ensureChunk(chunkX, chunkY)
	chunkX, chunkY = floor(chunkX), floor(chunkY)
	local rows = self._tileChunks[chunkY]
	if not rows then
		-- Create the row
		rows = {}
		self._tileChunks[chunkY] = rows
		self._batchChunks[chunkY] = {}
	end

	local chunk = rows[chunkX]
	if not chunk then
		-- Create the chunk
		chunk = createTileData(self.HORIZONTAL_CELLS, self.VERTICAL_CELLS)
		rows[chunkX] = chunk
		self._batchChunks[chunkY][chunkX] = {}
	end
	---@diagnostic disable-next-line: return-type-mismatch
	return chunk
end

---Sets the tile at a given tile coordinate
---@param tileX integer
---@param tileY integer
---@param tileID integer? # The Tile or its ID, or `nil` to clear it
function TileMap:setTile(tileX, tileY, tileID)
	local chunkX, chunkY, localX, localY = self:tileToChunk(tileX, tileY)
	tileID = tileID or 0
	if tileID == 0 then
		-- Clear the tile
		local rowsOfChunks = self._tileChunks[chunkY]
		-- Return if the row doesn't exist
		if not rowsOfChunks then return end
		local chunk = rowsOfChunks[chunkX]
		if not chunk then return end
		chunk[self:localTileToIndex(localX, localY)] = 0
	else
		-- New tile
		local chunk = self:ensureChunk(chunkX, chunkY)
		chunk[self:localTileToIndex(localX, localY)] = tileID
	end
	self:rebuild()
end

---Queues a rebuild of the map data
function TileMap:rebuild()
	if not self._queuedRebuild then
		self._queuedRebuild = true
		self:queue("forceRebuild")
	end
end

local translatePoints
do
local t = {}
---Returns a (temporary) array of all points, translated
---@param offsetX number
---@param offsetY number
---@param points number[]
---@return number[]
function translatePoints(offsetX, offsetY, points)
	tclear(t)
	for i = 1, #points, 2 do
		local x, y = points[i], points[i + 1]
		t[i], t[i + 1] = offsetX + x, offsetY + y
	end
	return t
end
end

---Forces a rebuild of the map data from the tile IDs
function TileMap:forceRebuild()
	self._queuedRebuild = false

	-- Clear all batches
	local batchChunks = self._batchChunks
	for _, rowsOfBatches in pairs(batchChunks) do
		for _, batches in pairs(rowsOfBatches) do
			for _, batch in pairs(batches) do
				batch:clear()
			end
		end
	end

	local tileSet = self._tileSet
	if not tileSet then return end

	local TILE_WIDTH, TILE_HEIGHT = self._tileWidth, self._tileHeight
	local VERTICAL, HORIZONTAL = self.VERTICAL_CELLS, self.HORIZONTAL_CELLS
	local CHUNK_WIDTH, CHUNK_HEIGHT = TILE_WIDTH * HORIZONTAL, TILE_HEIGHT * VERTICAL
	local tileChunks = self._tileChunks

	-- Add the tiles to every SpriteBatch
	for chunkY, rowOfChunks in pairs(tileChunks) do
		for chunkX, chunk in pairs(rowOfChunks) do
			-- Inside a chunk...
			local batches = batchChunks[chunkY][chunkX]
			for y = 1, VERTICAL do
				for x = 1, HORIZONTAL do
					local i = ((y - 1) * HORIZONTAL) + x
					local tileID = chunk[i]

					if tileID ~= 0 then
						-- Tile may exist
						local tile = tileSet.tiles[tileID]
						if not tile then
							error(("Tile ID %d doesn't exist in the TileSet"):format(tileID))
						end

						---@cast tile Tile
						local offsetX, offsetY = tile.offsetX or 0, tile.offsetY or 0
						local tilePosX, tilePosY =
							(x - 1) * TILE_WIDTH + offsetX,
							(y - 1) * TILE_HEIGHT + offsetY
						do

						-- Drawing...
						local tSource = tile.tSource
						if tSource then
							-- Add the quad, if there's a TextureSource
							local batch = batches[tSource.texture]
							if not batch then
								batch = love.graphics.newSpriteBatch(tSource.texture, 32, "dynamic")
								batches[tSource.texture] = batch
							end

							batch:add(tSource.quad, tilePosX, tilePosY)
						end
						end

						do
						---Physics...
						local shape = tile.shape
						if shape then
							-- Transform the points into a polygon
							self.body:_addShape(
								love.physics.newPolygonShape(
									translatePoints(
										tilePosX + (chunkX - 1) * CHUNK_WIDTH,
										tilePosY + (chunkY - 1) * CHUNK_HEIGHT,
										shape
									)
								)
							)
						end
						end
					end
				end
			end
		end
	end
end

function TileMap:draw()
	local CHUNK_WIDTH, CHUNK_HEIGHT =
		self._tileWidth * self.HORIZONTAL_CELLS,
		self._tileHeight * self.VERTICAL_CELLS
	for chunkY, batchRows in pairs(self._batchChunks) do
		for chunkX, batches in pairs(batchRows) do
			for _, batch in pairs(batches) do
				local x, y = (chunkX - 1) * CHUNK_WIDTH, (chunkY - 1) * CHUNK_HEIGHT
				love.graphics.draw(batch, x, y)
			end
		end
	end
end

---[INTERNAL] Ran when deserializing chunk data
function TileMap:_onRawTileDataChanged()
	local batchChunks = self._batchChunks
	for y, tileChunkRows in pairs(self._tileChunks) do
		local batchChunkRows = batchChunks[y]
		if not batchChunkRows then
			-- Create the row if it doesn't exist
			batchChunkRows = {}
			batchChunks[y] = batchChunkRows
		end

		for x, _ in pairs(tileChunkRows) do
			batchChunkRows[x] = {}
		end
	end
end

function TileMap._addDefinition(entry)
	entry:newInteger("_tileWidth", 16, 0, nil, nil, "%rebuild")
	entry:newInteger("_tileHeight", 16, 0, nil, nil, "%rebuild")
	entry:newObject("_tileSet", "TileSet")
	entry:newMap(
		"_tileChunks",
		entry:skip():newNumber("rowIndex"):last(),
		entry:skip():newArray(
			"columnIndex",
			entry:skip():newNumber("tileID"):last()
		):last(),
		nil,
		"%_onRawTileDataChanged"
	)
end

---@type ffilib
local ffi
local usingFFI = false
if ADORE_FORCE_FFI == nil then
	-- Global option to force FFI doesn't exist
	local success, jit = pcall(require, "_G.jit")
	if success then
		local enabled = jit.status()
		usingFFI = enabled
		ffi = require "_G.ffi"
	else
		-- Failed to load JIT
		usingFFI = false
	end
else
	usingFFI = ADORE_FORCE_FFI
end

---Creates a Lua array of the specified width and height
---@param width integer
---@param height integer
---@return number[]
local function createBasicData(width, height)
	if width * height == 32 then
		-- Returns 32 cells
		return {
			0,0,0,0,0,0,0,0,
			0,0,0,0,0,0,0,0,
			0,0,0,0,0,0,0,0,
			0,0,0,0,0,0,0,0,
		}
	else
		-- For other versions/sizes, create a table manually
		local t = tnew(width * height, 0)
		for i = 1, width * height do
			t[i] = 0
		end
		return t
	end
end

-- Optimize for number-only arrays
if usingFFI then
	function createTileData(width, height, numberOnly)
		-- Returns (width * height) + 1 cells, for parity with Lua
		if numberOnly then
			return ffi.new("double[?]", width * height + 1)
		else
			return createBasicData(width, height)
		end
	end
else
	createTileData = createBasicData
end

return TileMap
