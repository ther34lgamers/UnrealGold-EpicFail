//=============================================================================
// UGoldMaterials (Unreal 227): gives the level textures and mesh skins the normal maps and reflection values generated from the player's own
// install (tools/gen_materials.py -> packages NabNrm_<texture package>, scripts/build-materials.sh).
// A console interaction (227's UWinInteraction, kept across map changes), started by the Mod menu's Materials entry.
//
// After every map change it looks at the loaded textures: texture P.Group.Name gets NabNrm_P.Group.Name as its BumpMap (loaded
// on its own: DynamicLoadObject loads only that object), and the normal map gets the values from NabNrm_P.int, [Materials]
// Group.Name=<reflection strength>;<gloss exponent>;<metal tint>;<class>, stored as NAB RePumped's materials layer does:
// Specular = reflection strength (also what stock XOpenGL multiplies its highlight by), Diffuse = gloss / 16, Alpha = 1 - metal.
// Renderers:
//   NabGpuDrv          NAB's material shading for these normal maps (relief from the static lights, per-material reflections).
//   XOpenGLDrv (227)   its own bump mapping, which only lights with a NormalLightRadius drive and stock maps have none:
//                      bLightRadius gives every static light one (LightRadiusScale x its world radius), as 227 mappers do.
// Changing BumpMap on a texture is local: nothing is replicated, and saved games do not hold the texture packages.
//=============================================================================
class UGoldMaterials extends UWinInteraction config(User);

var() config bool bEnabled;             // false: the textures keep (or get back) no normal map
var() config bool bLightRadius;         // give static lights without a NormalLightRadius one (227 XOpenGLDrv's bump lighting)
var() config float LightRadiusScale;    // NormalLightRadius = LightRadiusScale x the light's world radius, 25 x (LightRadius + 1); 0.4: XOpenGL adds
                                        // every reaching light's bump term, and at full radius lit floors wash out to white
var() config float SpecularScale;       // scales every material's reflection strength
var config bool bDebug;                 // log what each map change did

var transient bool bPending;
var transient string Missing;           // ",P," for texture packages without a NabNrm_P (looked up once per session)
var transient string Present;

function Initialized()
{
	bRequestTick = True;
	bRemoveAfterMapchange = False;
	bPending = True;
}

function NotifyLevelChange()
{
	bPending = True;
}

function Tick(float Delta)
{
	if (!bPending || Viewport == None || Viewport.Actor == None || Viewport.Actor.bDeleteMe)
		return;
	bPending = False;
	Apply();
}

// Settings changed (the Materials window): apply again now.
function Refresh()
{
	SaveConfig();
	bPending = True;
}

static function string TopPackage(Object O)
{
	while (O.Outer != None)
		O = O.Outer;
	return string(O.Name);
}

function bool HasPackage(string P)
{
	local string K;

	K = "," $ Caps(P) $ ",";
	if (InStr(Present, K) >= 0)
		return True;
	if (InStr(Missing, K) >= 0)
		return False;
	// the package's class is the cheapest object to find it by; MayFail keeps the log quiet when there is none
	if (DynamicLoadObject("NabNrm_" $ P $ ".NabNrm_" $ P, class'Class', True) != None)
	{
		Present = Present $ K;
		return True;
	}
	Missing = Missing $ K;
	return False;
}

static function float NextValue(out string S)
{
	local int i;
	local string V;

	i = InStr(S, ";");
	if (i < 0)
	{
		V = S;
		S = "";
	}
	else
	{
		V = Left(S, i);
		S = Mid(S, i + 1);
	}
	return float(V);
}

function Apply()
{
	local Texture T, N, NoMap;          // NoMap stays None: "T.BumpMap = None" crashed 227's compiler
	local string P, Path, Rest, V;
	local int Given, Removed, Lights;
	local float Spec, Gloss, Metal;
	local Actor A;

	if (Missing == "")
		Missing = ",";
	if (Present == "")
		Present = ",";
	foreach AllObjects(class'Texture', T)
	{
		P = TopPackage(T);
		if (Left(P, 7) ~= "NabNrm_")
			continue;
		if (!bEnabled)
		{
			if (T.BumpMap != None && Left(TopPackage(T.BumpMap), 7) ~= "NabNrm_")
			{
				T.BumpMap = NoMap;
				Removed++;
			}
			continue;
		}
		if (T.BumpMap != None && !(Left(TopPackage(T.BumpMap), 7) ~= "NabNrm_"))
			continue;                   // the level's or a mod's own normal map
		if (!HasPackage(P))
			continue;
		Path = string(T);               // P.Group.Name
		Rest = Mid(Path, Len(P) + 1);
		N = Texture(DynamicLoadObject("NabNrm_" $ P $ "." $ Rest, class'Texture', True));
		if (N == None)
			continue;
		V = Localize("Materials", Rest, "NabNrm_" $ P);
		Spec = NextValue(V);
		Gloss = NextValue(V);
		Metal = NextValue(V);
		if (Gloss <= 0)
		{
			Spec = 0.15;
			Gloss = 24;
			Metal = 0.2;
		}
		N.Specular = Spec * SpecularScale;
		N.Diffuse = Gloss / 16.0;
		N.Alpha = 1.0 - Metal;
		T.BumpMap = N;
		Given++;
	}
	if (bEnabled && bLightRadius && Viewport.Actor != None)
		foreach AllObjects(class'Actor', A)      // (an Actor iterator called on Viewport.Actor crashed 227's compiler)
			if (A.Level == Viewport.Actor.Level && !A.bDeleteMe && A.LightType != 0 && A.LightRadius > 0 && A.LightBrightness > 0 && (A.bStatic || !A.bMovable) && A.NormalLightRadius <= 0)
			{
				A.NormalLightRadius = 25.0 * (A.LightRadius + 1) * LightRadiusScale;
				Lights++;
			}
	if (bDebug || Given > 0 || Removed > 0)
		Log("UGoldMaterials:" @ Given @ "textures with normal maps," @ Removed @ "removed," @ Lights @ "lights given a NormalLightRadius", 'UGoldMaterials');
}

// The window's Defaults button (config variables' class defaults hold the ini's values: keep these the same as defaultproperties).
function SetDefaults()
{
	bEnabled = True;
	bLightRadius = True;
	LightRadiusScale = 0.4;
	SpecularScale = 1.0;
}

defaultproperties
{
	bEnabled=True
	bLightRadius=True
	LightRadiusScale=0.4
	SpecularScale=1.0
}
