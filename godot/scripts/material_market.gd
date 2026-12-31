extends RefCounted
## Regras puras do mercado. Revenda sempre abaixo da compra.
static func prices(depot_tier: int, city_halls: int, base_buy: int, base_sell: int) -> Dictionary:
	var buy_discount: int = mini(depot_tier, 3) * 10 + (10 if city_halls > 0 else 0)
	var sell_bonus: int = mini(depot_tier, 3) * 18 + (15 if city_halls > 0 else 0)
	var buy: int = maxi(150, base_buy - buy_discount)
	# Spread minimo de 10% evita arbitragem de ida e volta.
	var sell: int = mini(base_sell + sell_bonus, int(floor(float(buy) * 0.90)))
	return {"buy_unit": buy, "sell_unit": maxi(0, sell)}
