//=============================================================================
// UGoldMaterialsStart (Unreal 227): starts UGoldMaterials from a map URL (?Mutator=UGoldMaterials.UGoldMaterialsStart), for
// runs that never build the menus (scripts/gpu-parity.sh, scripts/materials-shots.sh). Players get it from the
// Mod menu's Materials entry instead.
//=============================================================================
class UGoldMaterialsStart expands Mutator;

function PostBeginPlay()
{
	local WindowConsole C;

	Super.PostBeginPlay();
	foreach AllObjects(class'WindowConsole', C)
		if (C.Viewport != None)
			C.FindInteraction(class'UGoldMaterials', True);
}
