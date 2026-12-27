# Stage 8 grouped-rest layout reference

Source: Eillcon/old_configs at ec33d2d1b73559b5d3ae8029fcd422f1e9b4b5a2, read-only.
Saved snapshot/home/.local/state/quickshell/settings.json selects barStyle=grouped,
barHeight=24, barMargin=0, barSideMargin=3, barSides=capsule, islandAttached=true,
workspaceStyle=dots, workspaceCount=10, workspaceMax=10, workspaceMode=shared.
The saved dock is disabled; island refers to the top-centre resting notch.

| Detail | Original source under linux/desktop/impasto/config | Stage 8 correction |
| --- | --- | --- |
| Screen-centred island | bar/Bar.qml:126–127, 813–815 | panel/Panel.qml: island x = (layoutWidth - width)/2 |
| Grouped left positioning | bar/Bar.qml:1106–1109 | x = island.x - gap - width, not edge margin |
| Grouped right positioning | bar/Bar.qml:1130–1133 | x = island.x + island.width + gap, not screen right |
| Capsule gap | theme/Theme.qml:321 | panel.json spacing 8 |
| Side capsule y/height | Bar.qml:1109,1133; bar/widgets/BarZone.qml group.height | y 3; height 24 - 3 = 21 |
| Workspace dots | bar/widgets/WorkspacesWidget.qml:56–63,130–139,199–241 | 6px dots, 22px active mark, 8px slot space, 20px padding, accent active/occupied, 0.55 occupied opacity, #4d4d4d default empty |
| Tray | bar/widgets/TrayWidget.qml slot, mark, pad and implicitHeight | 18px slots, round(24 * .44) = 11px artwork, 3px padding and 21px height |
| Runtime | saved barEverywhere=true | one bounded top surface per screen |

The previous implementation used edge anchoring, which corresponds to the
original spread arrangement, not the saved grouped arrangement. It was a
layout defect. The side groups now use the explicit grouped coordinates.
The live isolated suite checks resulting QML item coordinates, 8px gaps,
centering and 3/21px side geometry. Personal IPC reports those coordinates.
Local tests cannot execute QML without the installed desktop; VM confirmation
is necessary. Additional module ordering, tray overflow/menu treatment,
expanded island, theme glass sheen/refraction and activity behavior are not
yet equivalent to the reference. No full Impasto migration claim.
