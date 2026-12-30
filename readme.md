# Neptasm Fork Mod
Graphical improvements for Megadimension Neptunia VII.

## Why does this fork exist:
Neptunia VII really dislikes being unfocused, leave it that way for a few minutes and it will crash, erasing your progress in the process.
I have been experimenting with open LLM models lately and wondered if they could fix this issue in the game.
It did, so I built these changes on top of Neptasm, since I really like the features it provides.
To be 100% transparent: all the features added to this project are vibecoded. I just tested the end result to confirm it is stable.

This is really just a personal endeavor, but I felt it could benefit other people.

## Added Features:
- Keep the game running while unfocused or minimized
- Mute while unfocused
- Block inputs while unfocused
  
KeepAlive and Mute are on by default; Block inputs is off by default. You can toggle all of them in the nep.ini configuration file.

##

## Features:
- FPS Unlock
- Camera angles unlock
- Resolution upscaling and downscaling
- Fitting resolution to the window size (Base game always renders at 1080p)
- Full window size control
- Partial ultrawide support (3D view renders properly, UI is stretched horizontally)
- Smol (3.35 KB)
- Nep Nep

## In short:
![main](examples/main.jpg)

## Install:
 1. Download the latest .zip file from [Releases](https://github.com/tlaik/neptasm/releases/)
 2. Extract both files inside - dinput8.dll and nep.ini - into the game's base folder.
     - You can find the game folder by right-clicking on your Nep game in Steam library, choosing "Properties", going to "Installed Files" tab and clicking "Browse".

Steam guide is also available [here](https://steamcommunity.com/sharedfiles/filedetails/?id=3008103481)!

## Configure:
 Default configuration already provides all the improvements, including unlocked framerate, camera angles and 2.0x resolution. Default screen/window size is 1920x1080.
 
 If you wish to tune it yourself - open the nep.ini file with any text editor. If needed, right-click on it and go to "Open With".
 
 All the options have self-explanatory names, mirroring the list of features, and have comments explaining their effect and suggested values.

## Ultrawide examples (Partial support):
![main](examples/uw_menu.jpg)

![main](examples/uw_ingame.jpg)

## Notes:
Tested only with the Steam version. GoG might or might not be supported - feel free to find it out yourself and report back.\
If you wish to partake in the delightful misery of editing the source code, use build.cmd along with [UASM](https://www.terraspace.co.uk/uasm.html) assembler and polink from [MASM32](https://masm32.com).

Comments in [d3dctx.asm](https://github.com/tlaik/neptasm/blob/main/src/d3dctx.asm) outline standing issues with fixing ultrawide UI stretch (if you ever feel like your life lacks pain and torment)

## Credits:
 - [MegaresolutionNeptunia](https://github.com/AterialDawn/MegaresolutionNeptunia) - Research into controlling the game resolution.
 - [KingKrouch](http://steamcommunity.com/profiles/76561198065895896) - Help with FPS unlock & ultrawide support.
