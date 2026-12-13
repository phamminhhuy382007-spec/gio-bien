class_name Festival
extends RefCounted
## Sea festival conditions (GDD 10.4).


## owner_trusts: Array of trust values of the shop owners who were asked (open shops only).
static func agreeing_owners(owner_trusts: Array, min_trust: float) -> int:
	var c := 0
	for t: float in owner_trusts:
		if t >= min_trust:
			c += 1
	return c


static func player_share(owners: int, bal: Dictionary) -> int:
	var f: Dictionary = bal["festival"]
	return maxi(0, int(f["budget"]) - owners * int(f["owner_contribution"]))


## Can the festival go ahead? permit = council vote result on day 21.
static func can_happen(owners: int, budget_paid: bool, permit: bool, bal: Dictionary) -> bool:
	return owners >= int(bal["festival"]["min_owners"]) and budget_paid and permit


static func is_ready_for_permit(owners: int, budget_paid: bool, bal: Dictionary) -> bool:
	return owners >= int(bal["festival"]["min_owners"]) and budget_paid
