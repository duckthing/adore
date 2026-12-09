<div align="center">
<h1>Adore</h1>
<img width="664" height="305" alt="adore-header-2" src="https://github.com/user-attachments/assets/95432403-e1b5-400d-a548-1ee37e417eed" />
</div>

> [!WARNING]
> Since the API hasn't needed many drastic changes in a while, I've decided to release this. There may still be large
> refactors, hidden problems, and missing features that need to be added, so try at your own risk.

Adore is a library to combine the productivity and comfort of Godot with the flexibility of Love2D. It was initially
created to have a common UI framework between all of my projects, and has grown over time. Please note that Adore
is not associated with either of those projects; I made this library because I like both.

Currently built for Love2D **11.5**, with target platforms of **Windows**, **Linux**, and **web**.

## Features
* 2D
	* Wrappers around physics (via `Physical2d`-inherited objects)
		* Multiple physics worlds are supported (via a new `CanvasLayer` with a new `Viewport`)
	* Lighting
		* Screen-space lighting (and optional shadows)
		* ...or no lighting, by default
	* Render to **every** resolution you can think of
		* Set a target resolution independent from the window
			* Set a scale mode; keep the aspect ratio, stretch to fit, or do no canvas scaling at all
		* Scale up the pixel scale to render at a low resolution at any window size
		* Each `CanvasLayer` can have their own `Viewport` with a separate render resolution
	* Render separate scenes to different `CanvasLayer`s, apply post-processing, and more
	* Optional culling on every Node2d
* UI/Control
	* Themes
		* Inherit from other themes
		* Set overrides for certain parts of the tree
	* Keyboard and gamepad navigation
		* ...which can be modified/disabled via `CoreUIContext` and the input stack
	* Scale, rotate, and animate Controls while keeping mouse input functional
	* Drag and drop data between elements
	* Clip children rendering or receiving input outside of the bounds of an ancestor element
* Asset loader
	* Load an asset only once, and reference it anywhere
	* Load `.glsl` files into a shader
	* Importer-like asset collections
		* Some asset collections can cache their results, for faster second-launches (optionally)
		* If you cache all assets, you can include the cache folder in your game export and remove your original assets
	* AtlasLoader can automatically put all of your assets into an atlas
		* No refactoring required; get your assets like normal, and it will be taken from the atlas if loaded
	* SheetLoader can make frames for each part of your spritesheet
	* Write your own asset handler for your own assets
* Input stack
	* Standard game input (which keeps track of pressed/released states and axes) supported through `GameContext`
	* Other inputs, such as keyboard shortcuts, are supported through `ShortcutContext`
	* Sink input to prevent other Contexts from receiving it
		* Disable all default input sinks included with Adore (through `CoreUIContext` and `MainLoopContext`)
* Animation
	* Keyframes mark certain points
		* Property tracks can either lerp or jump to a specific value, based on the track mode and value type
			* ...and in Godot fashion, anything can be animated, but not everything is smooth
			* ...and you need to define the types first
		* Method tracks can call methods on a `Node`
	* Play forwards and backwards, with varying speeds
* Tweens
	* A convenient way to create temporary animations
	* Tween a function parameter with `:tweenArgument`, and run custom code with little boilerplate
* Math
	* Convenient helpers for common operations on both `Node2d` and `Control`
	* Convert between world space, viewport space, and window space through `Viewport`
	* Math operations are able to avoid creating additional objects
		* In `Vec2` and `Rect2`, methods that are prefixed with `:i...` are in-place, meaning they overwrite the existing object
	* FFI is used wherever possible, when supported
* Game logic
	* Modify the game speed
	* Pause processing at any step of the tree
* Scenes
	* Save and load scenes to JSON, Lua, and binary
		* ...and easily write to other file formats!
		* Scenes are a flat array with Lua quirks (like self-referencing) handled automatically
		* `PackedScene` supports binary data within scenes
		* `TableScene` is simple, and works for most cases
	* Link other scenes, which can also link other scenes
		* Infinite loops are detected and prevented
	* Anything with defined properties can be de/serialized

Adore also includes **Toolbox**, an optional, work-in-progress editor.
* Easy to include and remove from your project (only one line!)
* Author scenes and save to any supported format
* Add Nodes or link scenes anywhere in the tree
* Edit properties in the inspector
	* Hot-reload properties (see [Hot-reloading with Lurker](https://github.com/duckthing/adore/wiki/Hot%E2%80%90reloading-with-Lurker))
* Open any scene to debug, including SceneFunctions written in Lua
* Start a game from any scene
* Catch errors as they happen
	* ...and resume a game after resolving them

## Minimal example
Clone the project into any folder. It may not work outside of your project root (`./adore`).
```sh
# Include Adore as a submodule (if you have an existing repository)
git submodule add https://github.com/duckthing/adore.git
# After adding the submodule, you'll have to update the submodules recursively
git submodule update --init --recursive

# Or as a basic clone
# (The project includes submodules, so you have to do a recursive clone)
git clone https://github.com/duckthing/adore.git --recursive
```
In `main.lua`, put the following:
```lua
local Adore = require "adore"

function love.load()
	local root = Adore:build()
	root:addMissingCallbacks()
end
```
When ran for one second, this should print to the console that you are missing a scene.
>[!WARNING]
>Do not set `love.update` or `love.draw`. Adore sets those with `root:addMissingCallbacks()`.

Scenes can be functions. Write your own in here.
```lua
--- scenes/level1.lua
local Adore = require "adore"
local Nodes = Adore.Nodes
local Node2d = Nodes("Node2d")
local Sprite = Nodes("Sprite")
local SceneFactory = Adore.Resources("SceneFactory")

local TextureLoader = Adore.Loader.getCollection("TextureLoader")
local playerImage = TextureLoader:get("assets/player.png")

---@type SceneFunction
local function mySceneFunction()
	-- Create a scene root
	local scene = Node2d()

	-- Build your tree...
	local sprite = Sprite()
	sprite:setTexture(playerImage)

	-- ...while adding your nodes to the scene root
	scene:addChild(sprite)

	-- Then return the scene root
	return scene
end

-- There are two ways to use scenes from a script:
-- 1. Return the function
--	* This doesn't tag the source file
return mySceneFunction

-- 2. Return a new SceneFactory
--	* Protection against infinite loops
--	* Don't forget the three dots; they tag the source file!
return SceneFactory(mySceneFunction, ...)

-- Somewhere else...
local level = require "scenes.level1"
root:changeSceneTo(level)


-- There's something else you have to do if you aren't writing a script
-- and are instead authoring a scene from Toolbox.
-- 1. Get the `ObjectLoader` collection
local ObjectLoader = Loader.getCollection("ObjectLoader")

-- 2. Get the asset from its path
--	* The second parameter, "SceneFactory", is for type checking
--	* Packed/TableScene inherits from SceneFactory
local level = ObjectLoader:get("scenes/level2.json", "SceneFactory")
```
You may want some way to get input now. Use a new `GameContext`.
```lua
local Adore = "adore"
local GameContext = Adore.Resources("GameContext")

local inputContext = GameContext({
	actions = {
		-- Actions are an independent value, from 0..1
		"left", "right", "up", "down",
		"interact",
	},
	pairs = {
		-- Pairs are combinations of different actions
		move = {"left", "right", "up", "down"},
	},
	scancodes = {
		-- Scancodes map to actions
		a = "left",
		d = "right",
		s = "down",
		w = "up",

		e = "interact",
	},
	gamepadAxes = {
		-- So do gamepad axes/buttons
		["leftx-"] = "left",
		["leftx+"] = "right",
		["lefty-"] = "up",
		["lefty+"] = "down",
	},
	gamepadButtons = {
		a = "interact"
	}
})
inputContext.name = "MyInput"

-- In your scene...
function myScene(parent)
	--...
	-- Push the Context
	-- When changing scenes, all pushed Contexts will be removed before instancing the new scene
	inputContext:push()
	return scene
end

-- Somewhere else...
local Player = Adore.Nodes("RigidBody"):extend()
Player.CLASS_NAME = "Player"

function Player:new(...)
	Player.super.new(self, ...)
	self.speed = 10
end

function Player:physicsUpdate(dt)
	-- :getVector() will normalize the input automatically
	local x, y = inputContext:getVector("move")
	--...
	if inputContext:isJustPressed("interact") then
		--...
	end
end
```
Maybe your scene isn't behaving. Load the editor (`Toolbox`) and press the backtick key <kbd>`</kbd> to open it.
```lua
-- main.lua
function love.load()
	local root = Adore
		-- Insert these lines before `:build`
		-- Order is important!

		-- [Recommended] Used by Toolbox for editor data like custom classes
		:config("project.toml")
		-- [Required] Loads Toolbox
		:with(require "adore.toolbox")

		-- Now, let's build the root
		:build(...)
	--...
end
```
Having experience with Godot will be very useful, but Adore has more differences that you'll find later. Setting up
sumneko's Lua Language Server may help; almost every part of Adore is annotated and documented.

> [!NOTE]
> The [wiki](https://github.com/duckthing/adore/wiki) will eventually have more information.

## Contributing
Feel free to open issues and pull requests. New features should be discussed in the issues before making a pull request.
Any content suspected to be assisted/created with generative AI/LLM (other than translation) will not be accepted due
to legal and ethical concerns.

## Platform Support
The target platforms for Adore is **Windows**, **Linux**, and **web** (through [love.js](https://github.com/Davidobot/love.js/)).
I do not have the ability to test Android, iOS, and Mac right now.

> [!NOTE]
> Some parts of Adore do not work on all targets. See [Platform Issues](https://github.com/duckthing/adore/wiki/Platform-Issues-(Incompatibility))
> for more information.

## Acknowledgments
These projects are used within Adore (inside `./lib`). You are also required to acknowledge them in your projects.

* classic, flux, json.lua, and shash.lua (by *rxi*, MIT)
* nativefs (by *megagrump*, MIT)
* tinytoml (by *FourierTransformer*, MIT)
* numberlua (by *David Manura*, MIT)
* InputField (by *Marcus 'ReFreezed' Thunström*, MIT)
* Runtime-TextureAtlas (by *EngineerSmith*, MIT)
* Serpent (by *Paul Kulchenko*, MIT)
* fzy (by *Seth Warn*, MIT)
* lua-path (by *Alexey Melnichuk*, MIT)

## License
Unless otherwise noted, all files outside of `./lib` are licensed under the terms of the [zlib license](./LICENSE).
There are a few dependencies that are under a different license, which all require acknowledgment by your project.
