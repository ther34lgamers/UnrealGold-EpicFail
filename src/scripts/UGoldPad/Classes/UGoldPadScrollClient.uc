//=============================================================================
// UGoldPadScrollClient (Unreal 227): scrolls the Gamepad page where the screen is too short for it.
// (The page's class is set in defaultproperties: "ClientClass = class'UGoldPadClientWindow'" in Created, as UMenu's scroll
// clients do it, crashed 227's compiler.)
//=============================================================================
class UGoldPadScrollClient extends UWindowScrollingDialogClient;

defaultproperties
{
	ClientClass=Class'UGoldPadClientWindow'
	FixedAreaClass=None
}
