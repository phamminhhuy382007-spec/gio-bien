class_name Endings
extends RefCounted
## Ending decision, in priority order (GDD 2.7).
## ctx: {bankrupt: bool, sold: bool, debt_status: "paid"|"restructured"|"failed", vitality: float,
##       resort: "rejected"|"amended"|"as_is"}


static func determine(ctx: Dictionary, bal: Dictionary) -> String:
	var e: Dictionary = bal["endings"]
	if bool(ctx.get("bankrupt", false)):
		return "E5"
	if bool(ctx.get("sold", false)):
		return "E4"
	var debt_status := str(ctx.get("debt_status", "failed"))
	if debt_status != "paid" and debt_status != "restructured":
		return "E5"
	var v := float(ctx.get("vitality", 0.0))
	var resort := str(ctx.get("resort", "as_is"))
	if v >= float(e["e1_vitality"]) and (resort == "rejected" or resort == "amended"):
		return "E1"
	if v >= float(e["e2_vitality"]) and resort == "amended":
		return "E2"
	return "E3"
