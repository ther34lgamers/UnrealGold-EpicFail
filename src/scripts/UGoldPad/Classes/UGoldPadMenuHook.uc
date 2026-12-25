//=============================================================================
// UGoldPadMenuHook (Unreal 227): a player interaction that wants the keys the pad presses in the classic menus before the menu gets
// them (UGoldPadInput.MenuKey; UGoldMenus' UGoldMenuDraw). The player's own keys reach it as KeyEvent.
//=============================================================================
class UGoldPadMenuHook extends PlayerInteraction
	abstract;

// A key (EInputKey) pressed by the pad in a classic menu; True: used up
function bool MenuKey(byte K)
{
	return False;
}
