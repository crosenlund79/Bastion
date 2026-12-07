class_name VoxelMat
extends RefCounted
## Voxel material ids (UV.x in meshes; interpreted by voxel_model.gdshader).

const SOLID := 1      ## colour as stored
const PAINT_A := 2    ## army paint, main tone (stored colour = shade multiplier)
const PAINT_B := 3    ## army paint, camouflage tone
const TEAM := 4       ## identification markings (army colour)
const GLASS := 5      ## dark glossy
const METAL := 6      ## glossy steel
const GLOW := 7       ## warm lamp / window light (emissive)
const GLOW_RED := 8   ## red beacon (emissive)
const TRACK := 9      ## rubber / track links
const GLOW_CYAN := 10 ## instrument screens (emissive)

const SHADE := Color(1, 1, 1)
