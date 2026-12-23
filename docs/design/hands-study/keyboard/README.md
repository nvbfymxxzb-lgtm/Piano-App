# Practice keyboard preview

These offline previews use the app's hand images and the positions, key spacing and target numbers returned by the Swift layout. The keyboard surface and type are reconstructed. This is a midway check before the simulator captures. Each group counts the simultaneous notes starting in that bar, beginning with 1.

## Sideways

![Nine groups on the sideways practice keyboard](hands-wide.jpg)

## Upright

![The same nine groups on the upright practice keyboard](hands-tall.jpg)

The short strip leaves the score room above it. Some palms and raised fingertips are cropped. The last three groups use separate hand labels because the silhouettes would overlap. Hand positions opens each side on its own keyboard so the full pose is easier to see. Both thumbs on G in Ode to Joy are the assignments in the existing guide. They do not settle which thumb a pianist should actually use.

## Verification of the assets

The app bundles 252 hand poses in two colours and orientations. The [source mesh and weights](../jointed/#what-i-verified-offline) are CC0. Each pose rotates the joints on the same skeleton at a 23.5 mm white key width. The hands were rendered from a fixed orthographic camera, 22 degrees from overhead, in Blender 4.3.2. Per-pose geometry and lighting are offline work. The iPad draws the existing bitmap at a uniform scale, with the finger numbers and highlights drawn separately.

An offline check of the subdivided mesh for every pose found 19 with intersecting surfaces. These were refitted and rendered again. The repeat sweep found zero intersecting nonadjacent faces across the 252 meshes. The smallest 3D separation between fingertip pad centres was 21.37 mm. The automated test also requires at least three quarters of a white key of separation after projection. These measurements do not establish whether the draft fingering feels comfortable to play.

The layout sweep covers both hand sizes, both hands together and each separately, two iPad sizes and every group of notes in the whole songs and their warm-ups. It checks the current assignment, thumb cues, key and pad locations, badge separation, image overlap, the nine reference moments and the separate views for the three crossings. Short custom loops and imported scores can produce additional shapes. A shape without a matching pose uses the key map.
